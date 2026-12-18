import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';
import test from 'node:test';

const packager = resolve('.github/ci/package-textbook-zip.sh');
const checker = resolve('.github/ci/check-textbook-zip.sh');
const publisher = resolve('.github/ci/publish-release-zips.sh');
const prefixChecker = resolve('.github/ci/check-release-prefix.sh');

function run(command, args, cwd) {
  return spawnSync(command, args, { cwd, encoding: 'utf8' });
}

function fixture(count) {
  const root = mkdtempSync(join(tmpdir(), 'textbook-zip-'));
  const pdfDir = join(root, 'pdf');
  mkdirSync(pdfDir);
  for (let index = 1; index <= count; index += 1) {
    writeFileSync(
      join(pdfDir, `day${String(index).padStart(2, '0')}-synthetic.pdf`),
      `%PDF-synthetic-${index}\n`,
    );
  }
  return { root, pdfDir };
}

test('packages exactly 36 PDFs under task-app-textbook/', () => {
  const { root, pdfDir } = fixture(36);
  try {
    const result = run('bash', [packager, pdfDir, 'task-app-textbook.zip'], root);
    assert.equal(result.status, 0, result.stderr);
    assert.equal(existsSync(join(root, 'task-app-textbook.zip')), true);
    const list = run('unzip', ['-Z1', 'task-app-textbook.zip'], root);
    assert.equal(list.status, 0, list.stderr);
    const entries = list.stdout.trim().split('\n');
    assert.equal(entries.filter((entry) => entry.endsWith('.pdf')).length, 36);
    assert.ok(
      entries.every(
        (entry) => entry === 'task-app-textbook/' || /^task-app-textbook\/[^/]+\.pdf$/.test(entry),
      ),
    );
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});

test('rejects missing 36th PDF before writing output ZIP', () => {
  const { root, pdfDir } = fixture(35);
  try {
    const result = run('bash', [packager, pdfDir, 'task-app-textbook.zip'], root);
    assert.notEqual(result.status, 0);
    assert.match(result.stderr, /expected 36 PDFs/);
    assert.equal(existsSync(join(root, 'task-app-textbook.zip')), false);
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});

test('rejects unexpected entries in textbook ZIP', () => {
  const root = mkdtempSync(join(tmpdir(), 'textbook-zip-check-'));
  try {
    mkdirSync(join(root, 'task-app-textbook'));
    writeFileSync(join(root, 'task-app-textbook', 'not-a-pdf.txt'), 'bad\n');
    run('zip', ['-qr', 'bad.zip', 'task-app-textbook'], root);
    const result = run('bash', [checker, 'bad.zip'], root);
    assert.notEqual(result.status, 0);
    assert.match(result.stderr, /36 PDFs|unexpected entries/);
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
});

const salesName = 'task-app-curriculum.zip';
const textbookName = 'task-app-textbook.zip';
const answerName = 'task-app-answer.zip';
const destination = 'r2:test-bucket/releases/task-app/1.2.5/';
const previousTextbook = 'r2:test-bucket/releases/task-app/1.2.4/task-app-textbook.zip';
const listDestination = `lsf --files-only ${destination}`;
const publish = (source, name) =>
  `copyto --immutable -v --stats-one-line ${source} ${destination}${name}`;

function publishRelease({
  mode = 'build',
  valid = true,
  existing = '',
  published = `${salesName}\n${textbookName}\n${answerName}`,
  listStatus = 0,
} = {}) {
  const { root, pdfDir } = fixture(valid ? 36 : 0);
  try {
    const fakeBin = join(root, 'bin');
    mkdirSync(fakeBin);
    writeFileSync(
      join(fakeBin, 'rclone'),
      `#!/usr/bin/env bash
set -eu
printf '%s\\n' "$*" >> calls
case "$1" in
  lsf)
    if [ ! -f listed ]; then
      touch listed
      printf '%s\\n' "$FAKE_EXISTING"
      exit "$FAKE_LIST_STATUS"
    fi
    printf '%s\\n' "$FAKE_PUBLISHED"
    ;;
  copyto)
    if [ "$2" != --immutable ]; then cp previous.zip "$3"; fi
    ;;
  *) exit 1 ;;
esac
`,
      { mode: 0o700 },
    );
    const localZip = mode === 'copy' ? 'previous.zip' : textbookName;
    if (valid) {
      const packaged = run('bash', [packager, pdfDir, localZip], root);
      assert.equal(packaged.status, 0, packaged.stderr);
    } else {
      writeFileSync(join(root, localZip), 'not a ZIP\n');
    }
    const result = spawnSync('bash', [publisher], {
      cwd: root,
      encoding: 'utf8',
      env: {
        ...process.env,
        PATH: `${fakeBin}:${process.env.PATH}`,
        BUCKET: 'test-bucket',
        RELEASE_PREFIX: 'releases/task-app/1.2.5/',
        PREVIOUS_VERSION: '1.2.4',
        TEXTBOOK_MODE: mode,
        ZIP_NAME: salesName,
        ZIP_PATH: salesName,
        TEXTBOOK_ZIP_NAME: textbookName,
        TEXTBOOK_ZIP_PATH: textbookName,
        ANSWER_ZIP_NAME: answerName,
        ANSWER_ZIP_PATH: answerName,
        FAKE_EXISTING: existing,
        FAKE_PUBLISHED: published,
        FAKE_LIST_STATUS: String(listStatus),
      },
    });
    return { ...result, calls: readFileSync(join(root, 'calls'), 'utf8').trim().split('\n') };
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
}

test('組版した教材 ZIP・販売 ZIP・答え合わせ用 ZIP を同じ版に上書きせず配置する', () => {
  const result = publishRelease();
  assert.equal(result.status, 0, result.stderr);
  assert.deepEqual(result.calls, [
    listDestination,
    publish(salesName, salesName),
    publish(textbookName, textbookName),
    publish(answerName, answerName),
    listDestination,
  ]);
});

test('前の版の教材 ZIP は検査したあとに R2 内でコピーする', () => {
  const result = publishRelease({ mode: 'copy' });
  assert.equal(result.status, 0, result.stderr);
  assert.deepEqual(result.calls, [
    listDestination,
    `copyto ${previousTextbook} ${textbookName}`,
    publish(salesName, salesName),
    publish(previousTextbook, textbookName),
    publish(answerName, answerName),
    listDestination,
  ]);
});

test('前の版の教材 ZIP が不正ならどちらの ZIP も配置しない', () => {
  const result = publishRelease({ mode: 'copy', valid: false });
  assert.notEqual(result.status, 0);
  assert.deepEqual(result.calls, [listDestination, `copyto ${previousTextbook} ${textbookName}`]);
});

for (const existing of [salesName, textbookName, answerName]) {
  test(`配置先に ${existing} があればどちらの ZIP も配置しない`, () => {
    const result = publishRelease({ existing });
    assert.notEqual(result.status, 0);
    assert.match(result.stdout, /既に存在します/);
    assert.deepEqual(result.calls, [listDestination]);
  });
}

test('配置先の読み取りに失敗したら ZIP を配置しない', () => {
  const result = publishRelease({ listStatus: 1 });
  assert.notEqual(result.status, 0);
  assert.deepEqual(result.calls, [listDestination]);
});

test('答え合わせ用 ZIP だけが見えなければ成功を返さない', () => {
  const result = publishRelease({ published: `${salesName}\n${textbookName}` });
  assert.notEqual(result.status, 0);
  assert.match(result.stdout, /配置先に .*task-app-answer\.zip が見つかりません/);
});

test('配置先に3つの ZIP が見えなければ成功を返さない', () => {
  const result = publishRelease({ published: salesName });
  assert.notEqual(result.status, 0);
  assert.match(result.stdout, /配置先に .*task-app-textbook\.zip が見つかりません/);
  assert.equal(result.calls.at(-1), listDestination);
});

// 組版の前に呼ぶ確認。前の版が無い手動実行でも配置済みの版で止まる事を、R2 を偽の rclone で試す。
function checkPrefix({ existing = '', listStatus = 0 } = {}) {
  const root = mkdtempSync(join(tmpdir(), 'release-prefix-'));
  try {
    const fakeBin = join(root, 'bin');
    mkdirSync(fakeBin);
    writeFileSync(
      join(fakeBin, 'rclone'),
      `#!/usr/bin/env bash
set -eu
printf '%s\\n' "$*" >> calls
printf '%s\\n' "$FAKE_EXISTING"
exit "$FAKE_LIST_STATUS"
`,
      { mode: 0o700 },
    );
    const result = spawnSync('bash', [prefixChecker], {
      cwd: root,
      encoding: 'utf8',
      env: {
        ...process.env,
        PATH: `${fakeBin}:${process.env.PATH}`,
        BUCKET: 'test-bucket',
        RELEASE_PREFIX: 'releases/task-app/1.2.5/',
        ZIP_NAME: salesName,
        TEXTBOOK_ZIP_NAME: textbookName,
        ANSWER_ZIP_NAME: answerName,
        FAKE_EXISTING: existing,
        FAKE_LIST_STATUS: String(listStatus),
      },
    });
    return { ...result, calls: readFileSync(join(root, 'calls'), 'utf8').trim().split('\n') };
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
}

test('組版前の確認は空の版の置き場なら通す', () => {
  const result = checkPrefix({ existing: 'unrelated.txt' });
  assert.equal(result.status, 0, result.stderr);
  assert.deepEqual(result.calls, [listDestination]);
});

for (const existing of [salesName, textbookName, answerName]) {
  test(`組版前の確認は ${existing} がある版で止める`, () => {
    const result = checkPrefix({ existing });
    assert.notEqual(result.status, 0);
    assert.match(result.stdout, /既に存在します/);
  });
}

test('組版前の確認は R2 の読み取りに失敗したら止める', () => {
  const result = checkPrefix({ listStatus: 1 });
  assert.notEqual(result.status, 0);
});
