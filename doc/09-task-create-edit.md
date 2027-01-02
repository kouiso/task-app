# Day 09: タスク作成・編集API実装

## 🎯 今日の学習目標

| 学習目標 | 実務での活用場面 | 習得レベル |
|---------|---------------|----------|
| **POST/PUT APIを実装する** | CRUD機能 | ✅ mutationで作成・更新できる |
| **フォームバリデーション** | データ品質 | ✅ Zodで安全にバリデーションできる |
| **リアルタイムUI更新** | ユーザー体験 | ✅ useMutation で自動更新できる |

## 💼 なぜこれを学ぶのか?

**タスク作成・編集は、タスク管理アプリのコア機能**です。Day 8のエラーハンドリング、Day 5のPrismaを組み合わせて、実務的なAPIを作ります。

- **バリデーション**: ユーザー入力を検証
- **最適化**: createTask後、自動的にキャッシュを更新
- **エラーハンドリング**: 予期しないエラーも適切に処理

## 📊 実装ステップ一覧

| パート | 内容 | ステップ数 | 所要時間 |
|--------|------|-----------|----------|
| **Part 1** | タスク作成API | 2ステップ | 25分 |
| **Part 2** | タスク編集API | 2ステップ | 20分 |
| **Part 3** | フロント連携・UI更新 | 1ステップ | 15分 |
| **合計** | - | **5ステップ** | **約60分** |

---

## 実装内容

### Part 1: タスク作成API(25分)

#### Step 1.1: スキーマ定義とバリデーション(所要時間:12分)

**このステップで学ぶこと**: Zod で入力値を厳密に検証。

**なぜ必要?**: フロントから送られた値が期待通りか確認。不正な値ではエラーを返す。

**コードの仕組み解説**:

```typescript
// filepath: src/server/api/schemas/task.ts
import { z } from 'zod';
import { TaskStatus, TaskPriority } from '@prisma/client';

/**
 * タスク作成時のバリデーション
 *
 * title: 1-100文字(必須)
 * description: オプション、1000文字以内
 * projectId: 必須(タスクは必ずプロジェクトに属する)
 * priority: LOW | MEDIUM | HIGH (デフォルト MEDIUM)
 * dueDate: 未来日のみ
 * assigneeId: オプション(他のユーザーに割り当て)
 */
export const createTaskSchema = z.object({
  title: z
    .string()
    .min(1, 'タイトルは必須です')
    .max(100, 'タイトルは100文字以内です'),

  description: z
    .string()
    .max(1000, '説明は1000文字以内です')
    .optional()
    .nullable(),

  projectId: z.string().min(1, 'プロジェクトを選んでください'),

  priority: z.enum(['LOW', 'MEDIUM', 'HIGH']).default('MEDIUM'),

  dueDate: z
    .string()
    .datetime('有効な日時形式で入力してください')
    .optional()
    .nullable()
    .refine(
      (date) => !date || new Date(date) > new Date(),
      '期限は現在より未来の日時を指定してください'
    ),

  assigneeId: z.string().optional().nullable(),
});

export type CreateTaskInput = z.infer<typeof createTaskSchema>;

/**
 * タスク更新時のバリデーション
 * 作成時と同じだが、すべてオプション
 */
export const updateTaskSchema = createTaskSchema.partial().extend({
  id: z.string().min(1, 'タスクIDが必須です'),
});

export type UpdateTaskInput = z.infer<typeof updateTaskSchema>;
```

**Zod機能説明**:
- `.min()/.max()`: 文字列長制限
- `.enum()`: 列挙値チェック
- `.refine()`: カスタムバリデーション(未来日確認)
- `.optional().nullable()`: 省略可能かつnullでも良い
- `.partial()`: すべてのフィールドをオプション化

---

#### Step 1.2: タスク作成mutationを実装(所要時間:13分)

**このステップで学ぶこと**: 実際のDB保存とエラーチェック。

**なぜ必要?**: バリデーション後、プロジェクト存在確認、権限チェック、保存処理を実装します。

**コードの仕組み解説**:

```typescript
// filepath: src/server/api/routers/task.ts
import { createTaskSchema, updateTaskSchema } from '../schemas/task';
import { createTRPCRouter, protectedProcedure } from '../trpc';
import { prisma } from '@/lib/prisma';
import { TRPCError } from '@trpc/server';
import { assertMemberPermission, findTaskWithPermission } from './_helpers/permission';

// 担当者にできるのは、そのプロジェクトのメンバーだけ
async function assertTaskAssigneeBelongsToProject(projectId: string, assigneeId: string) {
  const member = await prisma.projectMember.findUnique({
    where: { userId_projectId: { userId: assigneeId, projectId } },
    select: { id: true },
  });

  if (!member) {
    throw new TRPCError({
      code: 'BAD_REQUEST',
      message: '担当者にはこのプロジェクトのメンバーを指定してください',
    });
  }
}

export const taskRouter = createTRPCRouter({
  create: protectedProcedure
    .input(createTaskSchema)
    .mutation(async ({ ctx, input }) => {
      // 1. プロジェクトの存在確認 + 権限チェック
      const project = await prisma.project.findUnique({
        where: { id: input.projectId },
        include: { members: { where: { userId: ctx.session.userId } } },
      });

      if (!project) {
        throw new TRPCError({
          code: 'NOT_FOUND',
          message: 'プロジェクトが見つかりません',
        });
      }

      // 閲覧だけの VIEWER は追加できない
      assertMemberPermission(project.members, 'canEdit');

      // 2. 割り当て先ユーザーが存在するか確認
      if (input.assigneeId) {
        const assignee = await prisma.user.findUnique({
          where: { id: input.assigneeId },
          select: { id: true, isActive: true },
        });

        if (!assignee) {
          throw new TRPCError({
            code: 'NOT_FOUND',
            message: '割り当て先ユーザーが見つかりません',
          });
        }

        if (!assignee.isActive) {
          throw new TRPCError({
            code: 'BAD_REQUEST',
            message: '無効なユーザーには割り当てられません',
          });
        }

        await assertTaskAssigneeBelongsToProject(input.projectId, input.assigneeId);
      }

      // 3. タスクを作成
      const task = await prisma.task.create({
        data: {
          title: input.title,
          description: input.description,
          projectId: input.projectId,
          createdById: ctx.session.userId,
          assigneeId: input.assigneeId,
          priority: input.priority,
          dueDate: input.dueDate ? new Date(input.dueDate) : null,
          status: 'TODO',
        },
        include: {
          project: true,
          createdBy: {
            select: { id: true, name: true, avatar: true },
          },
          assignee: {
            select: { id: true, name: true, avatar: true },
          },
        },
      });

      console.log(`[AUDIT] Task created: ${task.id} by ${ctx.session.userId}`);

      return task;
    }),
});
```

**処理フロー**:
```
1. 入力値をZodで検証(型チェック)
2. プロジェクト存在 & 権限確認
3. 割り当て先ユーザー確認
4. DB に Task を INSERT
5. 関連データ(createdBy, assignee, project)も同時に取得
```

---

### Part 2: タスク編集API(20分)

#### Step 2.1: 編集権限の確認(所要時間:10分)

**このステップで学ぶこと**: プロジェクトで編集権限(canEdit)を持つメンバーだけが編集可。VIEWER は編集できません。

**なぜ必要?**: 他人のタスクを編集させてはいけません。`findTaskWithPermission` は、タスクの取得と権限の確認をまとめた配布済みの関数です。別のプロジェクトへ移す時は移動先の権限も確かめ、移動先のメンバーでない担当者は外します。

**コードの仕組み解説**:

```typescript
// filepath: src/server/api/routers/task.ts
// タスク編集 mutation
update: protectedProcedure
  .input(updateTaskSchema)
  .mutation(async ({ ctx, input }) => {
    const { id, ...updateData } = input;

    // 1. タスク存在確認 + 権限チェック
    const task = await findTaskWithPermission(id, ctx.session.userId, 'canEdit');

    // 状態の変更とその制限は updateStatus が受け持つ
    // 2. プロジェクト変更時の権限チェック
    const targetProjectId = updateData.projectId ?? task.projectId;
    const isProjectChanging = targetProjectId !== task.projectId;
    if (isProjectChanging) {
      // 参加していないプロジェクトへ移せないように、移動先の権限も確かめる
      const destination = await prisma.projectMember.findUnique({
        where: {
          userId_projectId: { userId: ctx.session.userId, projectId: targetProjectId },
        },
      });
      assertMemberPermission(destination ? [destination] : [], 'canEdit');
    }

    // 3. 担当者の確認
    let assigneeId = updateData.assigneeId;
    if (assigneeId) {
      await assertTaskAssigneeBelongsToProject(targetProjectId, assigneeId);
    } else if (assigneeId === undefined && isProjectChanging && task.assigneeId) {
      // 移動先のメンバーでない担当者は外す
      const stillMember = await prisma.projectMember.findUnique({
        where: {
          userId_projectId: { userId: task.assigneeId, projectId: targetProjectId },
        },
      });
      if (!stillMember) assigneeId = null;
    }

    // 4. タスクを更新
    const updatedTask = await prisma.task.update({
      where: { id },
      data: { ...updateData, assigneeId },
      include: {
        project: true,
        createdBy: {
          select: { id: true, name: true, avatar: true },
        },
        assignee: {
          select: { id: true, name: true, avatar: true },
        },
      },
    });

    console.log(`[AUDIT] Task updated: ${id} by ${ctx.session.userId}`);

    return updatedTask;
  }),
```

---

#### Step 2.2: ステータス・優先度変更API(所要時間:10分)

**このステップで学ぶこと**: 部分更新の専用プロシージャ。

**なぜ必要?**: ステータス変更だけ(優先度だけ)の軽量リクエストを作ることで、フロント側で細かい制御ができます。

**コードの仕組み解説**:

```typescript
// filepath: src/server/api/routers/task.ts
// ステータス変更
updateStatus: protectedProcedure
  .input(
    z.object({
      id: z.string(),
      status: z.enum(['TODO', 'IN_PROGRESS', 'DONE']),
    })
  )
  .mutation(async ({ ctx, input }) => {
    // 権限: canEdit(VIEWER は不可)
    const task = await findTaskWithPermission(input.id, ctx.session.userId, 'canEdit');

    // DONE → TODO への戻し禁止
    if (task.status === 'DONE' && input.status !== 'DONE') {
      throw new TRPCError({
        code: 'BAD_REQUEST',
        message: '完了済みのタスクは戻すことはできません',
      });
    }

    // 未完了に戻す時は、プロジェクトから外れた担当者を外す
    let assigneeId: null | undefined;
    if (input.status !== 'DONE' && task.assigneeId) {
      const stillMember = await prisma.projectMember.findUnique({
        where: {
          userId_projectId: { userId: task.assigneeId, projectId: task.projectId },
        },
      });
      if (!stillMember) assigneeId = null;
    }

    const updated = await prisma.task.update({
      where: { id: input.id },
      data: { status: input.status, assigneeId },
    });

    return updated;
  }),

// 優先度変更
updatePriority: protectedProcedure
  .input(
    z.object({
      id: z.string(),
      priority: z.enum(['LOW', 'MEDIUM', 'HIGH']),
    })
  )
  .mutation(async ({ ctx, input }) => {
    await findTaskWithPermission(input.id, ctx.session.userId, 'canEdit');

    const updated = await prisma.task.update({
      where: { id: input.id },
      data: { priority: input.priority },
    });

    return updated;
  }),
```

---

### Part 3: フロント連携・UI更新(15分)

#### Step 3.1: タスク作成フォームの実装(所要時間:15分)

**このステップで学ぶこと**: tRPCのuseMutation + キャッシュ更新。

**なぜ必要?**: APIでタスク作成後、タスク一覧を自動更新。ページリロード不要。

**コードの仕組み解説**:

```typescript
// filepath: src/app/dashboard/tasks/create/page.tsx
'use client';

import { useState } from 'react';
import { useRouter } from 'next/navigation';
import {
  Box,
  TextField,
  Button,
  Alert,
  CircularProgress,
  FormControl,
  InputLabel,
  Select,
  MenuItem,
  Typography,
} from '@mui/material';
import { api } from '@/trpc/react';

// API が受け取る優先度はこの3つだけ
const PRIORITIES = ['LOW', 'MEDIUM', 'HIGH'] as const;
type Priority = (typeof PRIORITIES)[number];

export default function CreateTaskPage() {
  const router = useRouter();
  const [error, setError] = useState<string | null>(null);
  const [loading, setLoading] = useState(false);

  const [formData, setFormData] = useState<{
    title: string;
    description: string;
    projectId: string;
    priority: Priority;
    dueDate: string;
    assigneeId: string;
  }>({
    title: '',
    description: '',
    projectId: '',
    priority: 'MEDIUM',
    dueDate: '',
    assigneeId: '',
  });

  const utils = api.useUtils();
  const createTask = api.task.create.useMutation({
    onSuccess: async (newTask) => {
      // キャッシュを無効化(自動的にtask.listが再フェッチされる)
      await utils.task.list.invalidate();

      // 作成したタスクの詳細ページへリダイレクト
      router.push(`/dashboard/tasks/${newTask.id}`);
    },
    onError: (err) => {
      setError(err.message);
    },
  });

  const projects = api.project.list.useQuery();
  // 担当者にできるのは、選んだプロジェクトのメンバーだけ
  const members =
    projects.data?.find((p) => p.id === formData.projectId)?.members ?? [];

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setError(null);
    setLoading(true);

    try {
      await createTask.mutateAsync({
        title: formData.title,
        description: formData.description || null,
        projectId: formData.projectId,
        priority: formData.priority,
        dueDate: formData.dueDate || null,
        assigneeId: formData.assigneeId || null,
      });
    } catch (err) {
      setError(err instanceof Error ? err.message : 'エラーが発生しました');
    } finally {
      setLoading(false);
    }
  };

  return (
    <Box sx={{ maxWidth: 600, mx: 'auto', mt: 4 }}>
      <Typography variant='h4' sx={{ mb: 3 }}>
        新しいタスクを作成
      </Typography>

      {error && (
        <Alert severity='error' sx={{ mb: 2 }}>
          {error}
        </Alert>
      )}

      <Box component='form' onSubmit={handleSubmit}>
        <TextField
          fullWidth
          label='タイトル'
          value={formData.title}
          onChange={(e) =>
            setFormData({ ...formData, title: e.target.value })
          }
          margin='normal'
          disabled={loading}
          required
        />

        <TextField
          fullWidth
          label='説明'
          value={formData.description}
          onChange={(e) =>
            setFormData({ ...formData, description: e.target.value })
          }
          margin='normal'
          multiline
          rows={4}
          disabled={loading}
        />

        <FormControl fullWidth margin='normal'>
          <InputLabel>プロジェクト</InputLabel>
          <Select
            value={formData.projectId}
            onChange={(e) =>
              // 前のプロジェクトのメンバーが担当に残らないように、担当も空にする
              setFormData({
                ...formData,
                projectId: e.target.value,
                assigneeId: '',
              })
            }
            disabled={loading || projects.isLoading}
          >
            {projects.data?.map((p) => (
              <MenuItem key={p.id} value={p.id}>
                {p.name}
              </MenuItem>
            ))}
          </Select>
        </FormControl>

        <FormControl fullWidth margin='normal'>
          <InputLabel>優先度</InputLabel>
          <Select
            value={formData.priority}
            onChange={(e) =>
              setFormData({
                ...formData,
                priority: PRIORITIES.find((p) => p === e.target.value) ?? 'MEDIUM',
              })
            }
          >
            <MenuItem value='LOW'>低</MenuItem>
            <MenuItem value='MEDIUM'>中</MenuItem>
            <MenuItem value='HIGH'>高</MenuItem>
          </Select>
        </FormControl>

        <TextField
          fullWidth
          label='期限'
          type='datetime-local'
          value={formData.dueDate}
          onChange={(e) =>
            setFormData({ ...formData, dueDate: e.target.value })
          }
          margin='normal'
          disabled={loading}
          InputLabelProps={{ shrink: true }}
        />

        <FormControl fullWidth margin='normal'>
          <InputLabel>割り当て先</InputLabel>
          <Select
            value={formData.assigneeId}
            onChange={(e) =>
              setFormData({ ...formData, assigneeId: e.target.value })
            }
            disabled={loading || !formData.projectId}
          >
            <MenuItem value=''>割り当てない</MenuItem>
            {members.map((m) => (
              <MenuItem key={m.user.id} value={m.user.id}>
                {m.user.name}
              </MenuItem>
            ))}
          </Select>
        </FormControl>

        <Button
          fullWidth
          variant='contained'
          type='submit'
          sx={{ mt: 3 }}
          disabled={loading}
        >
          {loading ? <CircularProgress size={24} /> : '作成'}
        </Button>
      </Box>
    </Box>
  );
}
```

**useMutationの特徴**:
- `onSuccess`: 成功時に実行(キャッシュ無効化など)
- `onError`: エラー時に実行(エラー表示など)
- `mutateAsync`: async/awaitで使用可能
- `utils.task.list.invalidate()`: キャッシュを削除 → 次回アクセス時に再フェッチ

---

## ✅ 今日の成果

以下の内容を実装できたことを確認:

1. **Zod バリデーション**
   - [ ] createTaskSchema で入力値チェック
   - [ ] 日時、文字列長、enum値を検証

2. **タスク作成API**
   - [ ] プロジェクト存在 & 権限確認
   - [ ] 割り当て先ユーザー確認
   - [ ] タスクをDB保存

3. **タスク編集API**
   - [ ] 編集権限チェック(VIEWER を除くメンバー)
   - [ ] ステータス・優先度の個別変更

4. **フロント連携**
   - [ ] useMutation でAPI呼び出し
   - [ ] キャッシュ無効化で自動更新
   - [ ] エラーハンドリング

---

## まとめ

- **Zod**: 型安全なバリデーション
- **mutation**: データ変更API
- **権限チェック**: プロジェクトの編集権限を持つメンバーが編集
- **useMutation**: フロント側のフック
- **キャッシュ管理**: invalidate で再フェッチ

次回(Day 10)はタスク削除・検索・フィルタリング機能です。
