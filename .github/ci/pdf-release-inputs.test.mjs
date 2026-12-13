import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import test from 'node:test';

const script = resolve('.github/ci/pdf-release-inputs.mjs');
const planner = resolve('.github/ci/plan-textbook-release.sh');
const workflow = readFileSync(resolve('.github/workflows/deploy-r2.yml'), 'utf8');

function git(cwd, ...args) {
  const result = spawnSync('git', args, {
    cwd,
    encoding: 'utf8',
    env: {
      ...process.env,
      GIT_AUTHOR_NAME: 'test',
      GIT_AUTHOR_EMAIL: 'test@example.com',
      GIT_COMMITTER_NAME: 'test',
      GIT_COMMITTER_EMAIL: 'test@example.com',
    },
  });
  assert.equal(result.status, 0, `${args.join(' ')}\n${result.stderr}`);
}

function fixture() {
  const root = mkdtempSync(join(tmpdir(), 'pdf-release-inputs-'));
  git(root, 'init', '-q', '-b', 'main');
  writeFileSync(join(root, 'README.md'), 'base\n');
  git(root, 'add', 'README.md');
  git(root, 'commit', '-q', '-m', 'chore: base');
  git(root, 'tag', 'v1.2.4');
  return root;
}

function commitFile(root, path, text = 'synthetic\n') {
  mkdirSync(dirname(join(root, path)), { recursive: true });
  writeFileSync(join(root, path), text);
  git(root, 'add', path);
  git(root, 'commit', '-q', '-m', `test: ${path}`);
}

function decide(root, { base = 'v1.2.4', head = 'HEAD' } = {}) {
  const output = join(root, 'github-output');
  const result = spawnSync('node', [script, '--base', base, '--head', head], {
    cwd: root,
    encoding: 'utf8',
    env: { ...process.env, GITHUB_OUTPUT: output },
  });
  assert.equal(result.status, 0, result.stderr);
  return readFileSync(output, 'utf8');
}

function withFixture(run) {
  const root = fixture();
  try {
    run(root);
  } finally {
    rmSync(root, { recursive: true, force: true });
  }
}

test('source-only change can reuse the previous textbook ZIP', () => {
  withFixture((root) => {
    commitFile(root, 'src/app.ts');
    const output = decide(root);
    assert.match(output, /^pdf_inputs_changed=false$/m);
    assert.match(output, /^pdf_inputs_reason=no PDF input changed in 1 path\(s\)$/m);
  });
});

for (const path of [
  'material/30days-curriculum/day01-synthetic.md',
  'material/style/book.css',
  'scripts/pdf-book/build_pdf_book.py',
  'scripts/pdf-book/toolchain/package-lock.json',
  'scripts/curriculum-qa/markdown_scan.py',
  'Makefile',
  '.github/workflows/pdf-book-gate.yml',
  '.github/actions/pdf-book-env/action.yml',
  '.github/ci/run.sh',
]) {
  test(`PDF input requires rebuild: ${path}`, () => {
    withFixture((root) => {
      commitFile(root, path);
      assert.match(decide(root), /^pdf_inputs_changed=true$/m);
    });
  });
}

for (const path of [
  '.github/ci/README.md',
  '.github/ci/phase/zip-contents.sh',
  '.github/ci/zip-contents.test.mjs',
]) {
  test(`known ZIP-only CI path can reuse: ${path}`, () => {
    withFixture((root) => {
      commitFile(root, path);
      assert.match(decide(root), /^pdf_inputs_changed=false$/m);
    });
  });
}

test('nested metadata that is not printed can reuse the previous textbook ZIP', () => {
  withFixture((root) => {
    commitFile(root, 'material/30days-curriculum/_meta/day01.json');
    assert.match(decide(root), /^pdf_inputs_changed=false$/m);
  });
});

test('referenced screenshot requires rebuild and orphan screenshot does not', () => {
  withFixture((root) => {
    commitFile(
      root,
      'material/30days-curriculum/day01-synthetic.md',
      '![shot](screenshots/screen.png)\n',
    );
    git(root, 'tag', 'v1.2.5');
    commitFile(root, 'material/30days-curriculum/screenshots/screen.png', 'png\n');
    assert.match(decide(root, { base: 'v1.2.5' }), /^pdf_inputs_changed=true$/m);
  });
  withFixture((root) => {
    commitFile(root, 'material/30days-curriculum/screenshots/orphan.png', 'png\n');
    assert.match(decide(root), /^pdf_inputs_changed=false$/m);
  });
});

test('ZIP-only CI file mixed with source follows the PDF gate blast boundary', () => {
  withFixture((root) => {
    commitFile(root, '.github/ci/README.md');
    commitFile(root, 'src/app.ts');
    assert.match(decide(root), /^pdf_inputs_changed=true$/m);
  });
});

test('font dependency diff requires rebuild, unrelated package diff does not', () => {
  withFixture((root) => {
    commitFile(
      root,
      'package-lock.json',
      '{"packages":{"node_modules/react":{"version":"19.0.0"}}}\n',
    );
    assert.match(decide(root), /^pdf_inputs_changed=false$/m);
  });
  withFixture((root) => {
    commitFile(
      root,
      'package-lock.json',
      '{"packages":{"node_modules/@fontsource/noto-sans-jp":{"version":"1.0.0"}}}\n',
    );
    const output = decide(root);
    assert.match(output, /^pdf_inputs_changed=true$/m);
    assert.match(output, /font dependency changed/);
  });
});

test('deleted textbook input cannot be hidden by rename detection', () => {
  withFixture((root) => {
    const path = 'material/30days-curriculum/day01-synthetic.md';
    commitFile(root, path);
    git(root, 'tag', 'v1.2.5');
    git(root, 'rm', '-q', path);
    git(root, 'commit', '-q', '-m', 'test: delete input');
    assert.match(decide(root, { base: 'v1.2.5' }), /^pdf_inputs_changed=true$/m);
  });
});

test('unreadable base or diff failure never reports reusable', () => {
  withFixture((root) => {
    commitFile(root, 'src/app.ts');
    assert.match(decide(root, { base: 'missing-tag' }), /^pdf_inputs_changed=true$/m);
  });
});

function plan(root, previousVersion, { files = '', status = 0 } = {}) {
  const fakeBin = join(root, 'bin');
  mkdirSync(fakeBin);
  writeFileSync(
    join(fakeBin, 'rclone'),
    `#!/usr/bin/env bash
printf '%s\\n' "$*" >> calls
printf '%s' "$FAKE_RCLONE_FILES"
exit "$FAKE_RCLONE_STATUS"
`,
    { mode: 0o700 },
  );
  const output = join(root, 'github-output');
  writeFileSync(output, '');
  const result = spawnSync('bash', [planner, previousVersion], {
    cwd: root,
    encoding: 'utf8',
    env: {
      ...process.env,
      PATH: `${fakeBin}:${process.env.PATH}`,
      GITHUB_OUTPUT: output,
      BUCKET: 'test-bucket',
      TEXTBOOK_ZIP_NAME: 'task-app-textbook.zip',
      FAKE_RCLONE_FILES: files,
      FAKE_RCLONE_STATUS: String(status),
    },
  });
  return {
    status: result.status,
    output: readFileSync(output, 'utf8'),
    calls: readFileSync(join(root, 'calls'), { encoding: 'utf8', flag: 'a+' }),
  };
}

for (const [name, path, previousVersion] of [
  ['初回または手動のリリース', 'src/app.ts', ''],
  ['前のタグを読めないリリース', 'src/app.ts', '1.2.3'],
  ['PDF 入力が変わったリリース', 'material/style/book.css', '1.2.4'],
]) {
  test(`${name}は R2 を調べずに組版する`, () => {
    withFixture((root) => {
      commitFile(root, path);
      assert.deepEqual(plan(root, previousVersion), {
        status: 0,
        output: 'mode=build\n',
        calls: '',
      });
    });
  });
}

const listPreviousRelease = 'lsf --files-only r2:test-bucket/releases/task-app/1.2.4/\n';

test('PDF 入力が同じで前の版に教材 ZIP があればコピーする', () => {
  withFixture((root) => {
    commitFile(root, 'src/app.ts');
    assert.deepEqual(plan(root, '1.2.4', { files: 'task-app-textbook.zip\n' }), {
      status: 0,
      output: 'mode=copy\n',
      calls: listPreviousRelease,
    });
  });
});

test('PDF 入力が同じでも前の版に教材 ZIP がなければ組版する', () => {
  withFixture((root) => {
    assert.deepEqual(
      plan(root, '1.2.4', { files: 'task-app-curriculum.zip\ntask-app-textbook.zip.bak\n' }),
      { status: 0, output: 'mode=build\n', calls: listPreviousRelease },
    );
  });
});

test('R2 の読み取りに失敗したら前の版がないと見なさず停止する', () => {
  withFixture((root) => {
    assert.deepEqual(plan(root, '1.2.4', { status: 1 }), {
      status: 1,
      output: '',
      calls: listPreviousRelease,
    });
  });
});

function workflowJobs() {
  const [textbook, rest] = workflow.split('\n  textbook:\n')[1].split('\n  sales:\n');
  const [sales, deploy] = (rest ?? '').split('\n  deploy:\n');
  return { textbook, sales: sales ?? '', deploy: deploy ?? '' };
}

test('組版を教材ジョブで検査してから配布し、配置成功後に通知する', () => {
  const { textbook, deploy } = workflowJobs();
  assert.match(textbook, /runs-on: ubuntu-24\.04/);
  assert.match(
    textbook,
    /plan-textbook-release\.sh[\s\S]+pdf-book-env[\s\S]+pdf-full-build[\s\S]+pdf-full-verify[\s\S]+package-textbook-zip\.sh[\s\S]+name: task-app-textbook-zip/,
  );
  assert.match(deploy, /needs: \[version, textbook, sales\]/);
  assert.match(
    deploy,
    /download-artifact@[\s\S]+publish-release-zips\.sh[\s\S]+Notify course-library/,
  );

  const full = readFileSync(resolve('.github/workflows/pdf-book-full.yml'), 'utf8');
  assert.match(
    full,
    /pdf-full-verify[\s\S]+package-textbook-zip\.sh[\s\S]+name: task-app-textbook-zip/,
  );
});

test('配置済みの版は rclone を入れた直後、組版より前に止める', () => {
  const { textbook } = workflowJobs();
  // 手動実行では前の版が空なので、rclone の導入を前の版の有無で飛ばさない
  assert.match(
    textbook,
    /- name: Install rclone\n\s+run: bash \.github\/ci\/install-release-rclone\.sh/,
  );
  assert.match(
    textbook,
    /install-release-rclone\.sh[\s\S]+RELEASE_PREFIX: releases\/task-app\/\$\{\{ steps\.release\.outputs\.version \}\}\/[\s\S]+check-release-prefix\.sh[\s\S]+plan-textbook-release\.sh[\s\S]+pdf-book-env/,
  );
});

test('販売 ZIP は教材ジョブと別に組み、教材が落ちても artifact を残す', () => {
  const { textbook, sales, deploy } = workflowJobs();
  assert.match(sales, /needs: \[version\]/);
  assert.doesNotMatch(sales, /needs\.textbook/);
  assert.match(
    sales,
    /build-zip\.sh[\s\S]+check-sale-package\.sh[\s\S]+upload-artifact@[\s\S]+name: task-app-zip/,
  );
  assert.doesNotMatch(textbook, /build-zip\.sh/);
  assert.doesNotMatch(deploy, /build-zip\.sh/);
  assert.match(deploy, /needs\.sales\.result == 'success'/);
  assert.match(
    deploy,
    /download-artifact@[\s\S]+name: task-app-zip[\s\S]+publish-release-zips\.sh/,
  );
});
