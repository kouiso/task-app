# Day 15: ファイルアップロード・画像管理

## 🎯 今日の学習目標

| 学習目標 | 実務での活用場面 | 習得レベル |
|---------|---------------|----------|
| **ファイルアップロード処理** | 画像・ドキュメント添付 | ✅ FormData で送信できる |
| **Cloudinary連携** | クラウドストレージ | ✅ 画像をクラウドに保存できる |
| **画像最適化・プレビュー** | パフォーマンス | ✅ Next.js Image で最適化できる |

## 💼 なぜこれを学ぶのか?

**実務アプリでは、画像やファイルのアップロードが必須**です。ローカルに保存するのではなく、クラウドストレージ(Cloudinary、AWS S3など)を使用します。

- **ローカル保存**: 容量制限、削除管理が煩雑
- **クラウドストレージ**: スケーラブル、CDN配信で高速

## 📊 実装ステップ一覧

| パート | 内容 | ステップ数 | 所要時間 |
|--------|------|-----------|----------|
| **Part 1** | Cloudinary 設定・API | 2ステップ | 25分 |
| **Part 2** | タスク添付ファイル | 2ステップ | 20分 |
| **Part 3** | 画像プレビュー・表示 | 1ステップ | 15分 |
| **合計** | - | **5ステップ** | **約60分** |

---

## 実装内容

### Part 1: Cloudinary設定・API(25分)

#### Step 1.1: Cloudinary 環境構築(所要時間:12分)

**このステップで学ぶこと**: Cloudinary APIの設定。

**なぜ必要?**: フロント・バック両側で認証が必要。API呼び出しを安全に行います。

**コードの仕組み解説**:

```bash
# 1. Cloudinary に登録
# https://cloudinary.com にアクセス → 無料登録
# ダッシュボードから、以下を確認:
# - Cloud Name: xxxxxx
# - API Key: xxxxxx
# - API Secret: xxxxxx

# サーバー側で使う SDK を入れる
npm install cloudinary

# 2. .env に追加
NEXT_PUBLIC_CLOUDINARY_CLOUD_NAME=your_cloud_name
CLOUDINARY_API_KEY=your_api_key
CLOUDINARY_API_SECRET=your_api_secret

# 3. Settings → Upload で upload preset を作る
# - Signing mode: Unsigned
# - Folder と Public ID prefix: 空のまま(画面で決めた publicId が変わるため)
# - Overwrite: オフ
# - Allowed formats: jpg, png, gif, webp
```

**フロント側: Cloudinary Widget**:

```typescript
// filepath: src/lib/cloudinary.ts
/**
 * Cloudinary Upload Widget を使用
 *
 * メリット:
 * - ブラウザ側でアップロード(サーバー経由不要)
 * - 削除も簡単
 * - プリセット設定で自動リサイズ可能
 *
 * フロー:
 * 1. ユーザーが画像を選択
 * 2. ブラウザ → Cloudinary へ直接アップロード
 * 3. 返ってきた public_id をDBに保存
 *
 * public_id は task-app/<タスクのID>/<ランダムな値> にする。
 * サーバーはこの形を見て、ほかのタスクのファイルの登録と削除を断る
 */

// Upload Widget が返す値のうち、このファイルで使う項目だけを定義
type CloudinaryUploadResult = {
  event: string;
  info: { public_id: string; secure_url: string };
};

type CloudinaryWidget = {
  openUploadWidget: (
    options: Record<string, unknown>,
    callback: (error: unknown, result: CloudinaryUploadResult | undefined) => void
  ) => void;
};

declare global {
  interface Window {
    cloudinary: CloudinaryWidget;
  }
}

export function openUploadWidget(
  taskId: string,
  onSuccess: (publicId: string, url: string) => void,
  onError?: (error: unknown) => void
) {
  if (!window.cloudinary) {
    console.error('Cloudinary SDK not loaded');
    return;
  }

  window.cloudinary.openUploadWidget(
    {
      cloudName: process.env.NEXT_PUBLIC_CLOUDINARY_CLOUD_NAME,
      uploadPreset: 'your_preset_name', // Cloudinary Dashboard で作成
      publicId: `task-app/${taskId}/${crypto.randomUUID()}`,
      resourceType: 'image', // 画像だけを受け付ける
      sources: ['local', 'url', 'camera'],
      maxFileSize: 5000000, // 5MB
      multiple: false,
      tags: ['task-attachment'],
    },
    (error, result) => {
      if (error) {
        onError?.(error);
      } else if (result?.event === 'success') {
        const publicId = result.info.public_id;
        const secureUrl = result.info.secure_url;
        onSuccess(publicId, secureUrl);
      }
    }
  );
}

// 画像URL生成(変換付き)
export function getCloudinaryUrl(publicId: string, options = {}) {
  const baseUrl = `https://res.cloudinary.com/${process.env.NEXT_PUBLIC_CLOUDINARY_CLOUD_NAME}/image/upload`;

  // 変換オプション例:
  // w_400,h_300,c_fill - 幅400px、高さ300px、填充
  // q_auto,f_auto - 品質自動、形式自動最適化
  const transforms = [
    'w_400,h_300,c_fill', // サムネイル用
    'q_auto',              // 品質自動最適化
    'f_auto',              // 形式自動最適化
  ].join('/');

  return `${baseUrl}/${transforms}/${publicId}`;
}
```

**HTML に Cloudinary SDK を追加**:

```typescript
// filepath: src/app/layout.tsx
// 配布済みの layout.tsx に <head> だけを足す(import・フォント・Providers はそのまま)
    <html
      lang="ja"
      className={`${inter.variable} ${jetBrainsMono.variable} ${notoSansJP.variable}`}
    >
      <head>
        {/* Cloudinary Upload Widget */}
        <script src="https://upload-widget.cloudinary.com/latest/global/loader.js" />
      </head>
      <body>
        <Providers>{children}</Providers>
      </body>
    </html>
```

---

#### Step 1.2: バック側・ファイル削除の処理(所要時間:13分)

**このステップで学ぶこと**: サーバー側でのCloudinary API呼び出し。

**なぜ必要?**: フロント側で削除しても、Cloudinaryに残すわけにいきません。バック側でも削除処理が必須。

**コードの仕組み解説**:

削除は、サーバーの1つの処理(Step 2.2 の `attachment.delete`)で行います。権限を確かめ、Cloudinary のファイルを消してから、DB の行を消します。ここでは Cloudinary を消す関数を作ります。

```typescript
// filepath: src/server/cloudinary.ts
import { TRPCError } from '@trpc/server';
import { v2 as cloudinary } from 'cloudinary';

cloudinary.config({
  cloud_name: process.env.NEXT_PUBLIC_CLOUDINARY_CLOUD_NAME,
  api_key: process.env.CLOUDINARY_API_KEY,
  api_secret: process.env.CLOUDINARY_API_SECRET,
});

export const destroyImage = async (publicId: string) => {
  const result = await cloudinary.uploader.destroy(publicId, { resource_type: 'image' });

  // 'not found' はもう消えている場合。DB の行を消せなかった後のやり直しで返る
  if (result.result !== 'ok' && result.result !== 'not found') {
    throw new TRPCError({
      code: 'INTERNAL_SERVER_ERROR',
      message: 'ファイル削除に失敗しました',
    });
  }
};
```

---

### Part 2: タスク添付ファイル(20分)

#### Step 2.1: Attachment テーブルの追加(所要時間:10分)

**このステップで学ぶこと**: Prismaスキーマにファイル情報を追加。

**なぜ必要?**: どのタスクにどのファイルが添付されているか管理。

**スキーマ追加**:

```prisma
// filepath: prisma/schema.prisma
model Attachment {
  id        String   @id @default(cuid())
  taskId    String   @db.VarChar(255)
  task      Task     @relation(fields: [taskId], references: [id], onDelete: Cascade)

  // Cloudinary 情報
  publicId  String   @unique @db.VarChar(255)
  url       String   @db.VarChar(1000)
  fileName  String   @db.VarChar(255)
  fileSize  Int      // バイト単位
  mimeType  String   @db.VarChar(100) // image/jpeg など

  // メタデータ
  uploadedBy String  @db.VarChar(255)
  user       User    @relation(fields: [uploadedBy], references: [id], onDelete: Cascade)

  createdAt DateTime @default(now())
  updatedAt DateTime @updatedAt

  @@index([taskId])
  @@index([uploadedBy])
}

model Task {
  // ... 既存フィールド
  attachments Attachment[]
}

model User {
  // ... 既存フィールド
  attachments Attachment[]
}
```

**マイグレーション実行**:
```bash
npx prisma migrate dev --name add_attachments
```

---

#### Step 2.2: ファイルアップロード・API(所要時間:10分)

**このステップで学ぶこと**: ファイル情報をDBに保存。

**なぜ必要?**: Cloudinary に保存されたファイル情報(publicId等)をDBにも記録。

**コードの仕組み解説**:

```typescript
// filepath: src/server/api/routers/_helpers/attachment.ts
import { TRPCError } from '@trpc/server';
import { prisma } from '@/lib/prisma';
import { findTaskWithPermission } from './permission';

// publicId がそのタスクの場所(task-app/<タスクのID>/<ランダムな値>)かを確かめる
export const isTaskPublicId = (publicId: string, taskId: string) => {
  const folder = `task-app/${taskId}/`;
  return publicId.startsWith(folder) && /^[0-9a-f-]{36}$/.test(publicId.slice(folder.length));
};

export const findDeletableAttachment = async (id: string, userId: string) => {
  const attachment = await prisma.attachment.findUnique({
    where: { id },
    select: {
      publicId: true,
      uploadedBy: true,
      taskId: true,
      task: { select: { createdById: true } },
    },
  });

  if (!attachment) {
    throw new TRPCError({
      code: 'NOT_FOUND',
      message: 'ファイルが見つかりません',
    });
  }

  // 今も編集権限があることを確かめる
  await findTaskWithPermission(attachment.taskId, userId, 'canEdit');

  // そのうえで、アップロード者 または タスク作成者のみ削除可
  if (attachment.uploadedBy !== userId && attachment.task.createdById !== userId) {
    throw new TRPCError({
      code: 'FORBIDDEN',
      message: '削除する権限がありません',
    });
  }

  // ほかのタスクの場所にあるファイルは消さない
  if (!isTaskPublicId(attachment.publicId, attachment.taskId)) {
    throw new TRPCError({
      code: 'BAD_REQUEST',
      message: 'このタスクのファイルではありません',
    });
  }

  return attachment;
};
```

```typescript
// filepath: src/server/api/routers/attachment.ts
import { prisma } from '@/lib/prisma';
import { protectedProcedure, createTRPCRouter } from '../trpc';
import { z } from 'zod';
import { destroyImage } from '@/server/cloudinary';
import { findDeletableAttachment, isTaskPublicId } from './_helpers/attachment';
import { findTaskWithPermission } from './_helpers/permission';

const cloudinaryUrlPrefix = `https://res.cloudinary.com/${process.env.NEXT_PUBLIC_CLOUDINARY_CLOUD_NAME}/`;

const uploadSchema = z
  .object({
    taskId: z.string(),
    publicId: z.string().min(1),
    url: z.string().url().startsWith(cloudinaryUrlPrefix),
    fileName: z.string(),
    fileSize: z.number(),
    mimeType: z.string().startsWith('image/'),
  })
  // 値は画面から来るので、そのタスクの場所の画像かを確かめる
  .refine((v) => isTaskPublicId(v.publicId, v.taskId), {
    message: 'このタスクのファイルではありません',
  })
  .refine(
    (v) => {
      // URL は /<cloud name>/image/upload/v<数字>/<publicId>.<拡張子> の形
      const head = `/${process.env.NEXT_PUBLIC_CLOUDINARY_CLOUD_NAME}/image/upload/`;
      const path = new URL(v.url).pathname;
      const rest = path.slice(head.length).replace(/^v\d+\//, '').replace(/\.[a-z0-9]+$/i, '');
      return path.startsWith(head) && rest === v.publicId;
    },
    { message: 'URL と publicId が一致しません' }
  );

export const attachmentRouter = createTRPCRouter({
  // ファイルアップロード情報を保存
  create: protectedProcedure
    .input(uploadSchema)
    .mutation(async ({ ctx, input }) => {
      // 1. タスク存在確認 + 権限チェック(VIEWER はアップロードできない)
      await findTaskWithPermission(input.taskId, ctx.session.userId, 'canEdit');

      // 2. ファイル情報を保存
      const attachment = await prisma.attachment.create({
        data: {
          taskId: input.taskId,
          publicId: input.publicId,
          url: input.url,
          fileName: input.fileName,
          fileSize: input.fileSize,
          mimeType: input.mimeType,
          uploadedBy: ctx.session.userId,
        },
        include: {
          user: { select: { id: true, name: true, avatar: true } },
        },
      });

      return attachment;
    }),

  // ファイル削除
  delete: protectedProcedure
    .input(z.object({ id: z.string() }))
    .mutation(async ({ ctx, input }) => {
      // 1. ファイル取得 + 権限チェック
      const attachment = await findDeletableAttachment(input.id, ctx.session.userId);

      // 2. 先に Cloudinary を消す。失敗したら行が残るので、もう一度削除できる
      await destroyImage(attachment.publicId);

      // 3. DB から削除
      await prisma.attachment.delete({
        where: { id: input.id },
      });

      return { success: true };
    }),
});
```

作ったルーターは `root.ts` に登録します。登録しないと、画面から `api.attachment` を呼べません。

```typescript
// filepath: src/server/api/root.ts (2行を足す)
import { attachmentRouter } from './routers/attachment';

// createTRPCRouter({ ... }) の中に足す
  attachment: attachmentRouter,
```

---

### Part 3: 画像プレビュー・表示(15分)

画面で添付を表示できるように、`task.getById` が添付も返すようにします。

```typescript
// filepath: src/server/api/routers/task.ts (抜粋)
// getById の include の中に足す
          attachments: {
            include: { user: { select: { id: true, name: true, avatar: true } } },
            orderBy: { createdAt: 'desc' },
          },
```

#### Step 3.1: ファイル表示UI(所要時間:15分)

**このステップで学ぶこと**: Next.js Image コンポーネントで最適化。

**なぜ必要?**: 大きな画像をそのまま表示するとページが遅くなります。Next.jsの自動最適化を活用。

**コードの仕組み解説**:

```typescript
// filepath: src/component/attachment-list.tsx
'use client';

import { useState } from 'react';
import {
  Box,
  Paper,
  Typography,
  Button,
  Grid,
  IconButton,
} from '@mui/material';
import Image from 'next/image';
import { Delete, Download } from '@mui/icons-material';
import { api } from '@/trpc/react';

interface Attachment {
  id: string;
  publicId: string;
  url: string;
  fileName: string;
  fileSize: number;
  mimeType: string;
  uploadedBy: string;
  user: { id: string; name: string | null; avatar: string | null };
}

export function AttachmentList({
  taskId,
  attachments,
}: {
  taskId: string;
  attachments: Attachment[];
}) {
  const utils = api.useUtils();
  const deleteAttachment = api.attachment.delete.useMutation({
    onSuccess: async () => {
      await utils.task.getById.invalidate({ id: taskId });
    },
    // 失敗した時は行が残るので、もう一度削除できる
    onError: () => alert('ファイル削除に失敗しました'),
  });

  return (
    <Box sx={{ mt: 3 }}>
      <Typography variant='h6' sx={{ mb: 2 }}>
        添付ファイル ({attachments.length})
      </Typography>

      <Grid container spacing={2}>
        {attachments.map((attachment) => (
          <Grid item xs={12} sm={6} md={4} key={attachment.id}>
            <Paper
              sx={{
                p: 2,
                position: 'relative',
                '&:hover .delete-btn': {
                  opacity: 1,
                },
              }}
            >
              {/* 画像プレビュー */}
              {attachment.mimeType.startsWith('image/') ? (
                <Box sx={{ position: 'relative', width: '100%', height: 200 }}>
                  <Image
                    src={attachment.url}
                    alt={attachment.fileName}
                    fill
                    style={{
                      objectFit: 'cover',
                      borderRadius: 4,
                    }}
                    sizes='(max-width: 768px) 100vw, 33vw'
                  />
                </Box>
              ) : (
                <Box
                  sx={{
                    width: '100%',
                    height: 200,
                    bgcolor: '#f0f0f0',
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                    borderRadius: 1,
                  }}
                >
                  <Typography color='textSecondary'>
                    {attachment.mimeType.split('/')[1].toUpperCase()}
                  </Typography>
                </Box>
              )}

              {/* ファイル情報 */}
              <Box sx={{ mt: 1 }}>
                <Typography
                  variant='subtitle2'
                  sx={{
                    overflow: 'hidden',
                    textOverflow: 'ellipsis',
                    whiteSpace: 'nowrap',
                  }}
                >
                  {attachment.fileName}
                </Typography>

                <Typography variant='caption' color='textSecondary'>
                  {(attachment.fileSize / 1024).toFixed(1)} KB
                </Typography>
              </Box>

              {/* アクション */}
              <Box sx={{ display: 'flex', gap: 1, mt: 1 }}>
                <Button
                  size='small'
                  href={attachment.url}
                  target='_blank'
                  rel='noopener noreferrer'
                  startIcon={<Download />}
                >
                  DL
                </Button>

                <IconButton
                  size='small'
                  className='delete-btn'
                  sx={{ opacity: 0, transition: 'opacity 0.2s' }}
                  onClick={() => deleteAttachment.mutate({ id: attachment.id })}
                  disabled={deleteAttachment.isPending}
                >
                  <Delete />
                </IconButton>
              </Box>
            </Paper>
          </Grid>
        ))}
      </Grid>

      {attachments.length === 0 && (
        <Typography color='textSecondary'>
          ファイルはまだありません
        </Typography>
      )}
    </Box>
  );
}

// 使用例
export function TaskDetailWithAttachments({ taskId }: { taskId: string }) {
  const { data: task } = api.task.getById.useQuery({ id: taskId });

  return (
    <Box>
      {/* タスク情報 ... */}

      {/* 添付ファイル表示 */}
      {task && (
        <AttachmentList
          taskId={taskId}
          attachments={task.attachments || []}
        />
      )}
    </Box>
  );
}
```

**Next.js Image コンポーネント**:
```typescript
<Image
  src={url}
  alt={fileName}
  fill  // コンテナに満たす
  style={{ objectFit: 'cover' }}
  sizes='(max-width: 768px) 100vw, 33vw' // レスポンシブ画像
  priority={false} // 遅延ロード
/>
// メリット:
// 1. 自動圧縮(JPEG → WebP)
// 2. 遅延ロード
// 3. Cloudinary との統合
// 4. サイズ自動計算
```

---

## ✅ 今日の成果

以下の内容を実装できたことを確認:

1. **Cloudinary 設定**
   - [ ] 環境変数設定
   - [ ] Upload Widget 実装
   - [ ] Cloudinary を消す関数の実装

2. **ファイル管理**
   - [ ] Attachment テーブル作成
   - [ ] アップロード・削除API

3. **表示・最適化**
   - [ ] 画像プレビュー
   - [ ] Next.js Image 使用
   - [ ] ダウンロードボタン

---

## まとめ

- **Cloudinary**: クラウド画像ホスティング
- **Upload Widget**: ブラウザからの直接アップロード
- **Attachment**: タスク ↔️ ファイル の関連付け
- **Next.js Image**: 自動最適化・遅延ロード
- **削除権限**: 編集権限を持つアップロード者 OR タスク作成者

次回(Day 16)はリアルタイム通知・WebSocket です。
