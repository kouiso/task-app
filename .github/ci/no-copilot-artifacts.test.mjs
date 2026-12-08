import assert from 'node:assert/strict';
import { existsSync, lstatSync, readdirSync, readFileSync, statSync } from 'node:fs';
import { join } from 'node:path';
import test from 'node:test';

function filesRecursively(dir) {
  if (!existsSync(dir)) return [];
  return readdirSync(dir).flatMap((name) => {
    const path = join(dir, name);
    return statSync(path).isDirectory() ? filesRecursively(path) : [path];
  });
}

test('Copilot 用の写しと配布元を残さない', () => {
  for (const path of [
    '.github/copilot-instructions.md',
    '.github/instructions',
    '.github/skills',
    'prompt/instructions',
    'prompt/prompt.md',
  ]) {
    assert.equal(existsSync(path), false, `${path} must be removed`);
  }
});

test('skills の正本は .agents で .claude は参照だけにする', () => {
  assert.ok(existsSync('.agents/skills/material-writing/SKILL.md'));
  const canonical = readdirSync('.agents/skills')
    .filter((name) => existsSync(join('.agents/skills', name, 'SKILL.md')))
    .sort();
  const bridge = readdirSync('.claude/skills').sort();
  assert.deepEqual(bridge, canonical);
  for (const name of bridge) {
    const path = join('.claude/skills', name);
    assert.ok(lstatSync(path).isSymbolicLink(), `${path} must be a symlink`);
    assert.ok(existsSync(join(path, 'SKILL.md')), `${path} must resolve to a skill`);
  }
});

test('AGENTS・CLAUDE・rules・skills が Copilot 配布を指さない', () => {
  const targets = [
    'AGENTS.md',
    'CLAUDE.md',
    ...filesRecursively('.claude/rules'),
    ...filesRecursively('.agents/skills'),
  ].filter((path) => existsSync(path));
  const offenders = targets.filter((path) =>
    /copilot|\.github\/instructions/i.test(readFileSync(path, 'utf8')),
  );
  assert.deepEqual(offenders, []);
});

test('AI rules sync は Gemini bridge だけを対象にする', () => {
  for (const path of [
    'scripts/sync-ai-rules.sh',
    '.github/ci/phase/rules.sh',
    '.github/workflows/sync-ai-rules.yml',
  ]) {
    assert.equal(
      /copilot/i.test(readFileSync(path, 'utf8')),
      false,
      `${path} must not reference Copilot`,
    );
  }
});

test('移行前後の skill 作業ログを Git の追加対象にしない', () => {
  const lines = readFileSync('.gitignore', 'utf8').split(/\r?\n/);
  for (const path of ['.agents/skills/bad/', '.claude/skills/bad/']) {
    assert.ok(lines.includes(path), `${path} must stay ignored`);
  }
});
