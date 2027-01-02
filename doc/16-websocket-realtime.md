# Day 16: リアルタイム機能・WebSocket通知

## 🎯 今日の学習目標

| 学習目標 | 実務での活用場面 | 習得レベル |
|---------|---------------|----------|
| **WebSocket 通信** | リアルタイム更新 | ✅ 複数クライアント間で同期できる |
| **新規コメント通知** | リアルタイム表示 | ✅ コメント投稿直後に関係者に通知 |
| **オンライン状態表示** | プレゼンス | ✅ ユーザーのオンライン状態表示 |

## 💼 なぜこれを学ぶのか?

**HTTP はリクエスト・レスポンス型**。サーバーからの主動的な通知ができません。WebSocket を使うと、サーバーからクライアントへ「あなたのタスクにコメントがきました」と主動通知できます。

- **HTTP Polling**: 定期的にサーバーに聞く(非効率)
- **WebSocket**: サーバーが主動的に通知(効率的・リアルタイム)

## 📊 実装ステップ一覧

| パート | 内容 | ステップ数 | 所要時間 |
|--------|------|-----------|----------|
| **Part 1** | Socket.io セットアップ | 2ステップ | 25分 |
| **Part 2** | リアルタイムコメント | 2ステップ | 20分 |
| **Part 3** | プレゼンス・オンライン状態 | 1ステップ | 15分 |
| **合計** | - | **5ステップ** | **約60分** |

---

## 実装内容

### Part 1: Socket.io セットアップ(25分)

#### Step 1.1: Socket.io サーバー実装(所要時間:12分)

**このステップで学ぶこと**: Next.js での WebSocket サーバー実装。

**なぜ必要?**: クライアント同士が通信できるように、サーバーがメッセージを仲介。

**コードの仕組み解説**:

```bash
# インストール
npm install socket.io socket.io-client
```

接続してよい人は、配布済みの `src/lib/session.ts` が発行する Cookie(名前は `session`、中身は JWT)で確かめます。tRPC と同じく、無効化された人と古いセッションは断ります。

```typescript
// filepath: src/server/socket.ts
import { Server as HTTPServer } from 'http';
import { Socket as ServerSocket, Server } from 'socket.io';
import { z } from 'zod';
import { prisma } from '@/lib/prisma';
import { hasPermission } from '@/lib/constant/roles';
import { verifySessionToken } from '@/lib/session';

// 文字数の条件は Day 12 の comment.create と同じ
const createCommentSchema = z.object({
  taskId: z.string().min(1),
  content: z.string().min(1).max(500),
});

const deleteCommentSchema = z.object({ commentId: z.string().min(1) });

let io: Server | null = null;

// 接続の時に確かめた内容。後のイベントでも照合に使う
type SocketSession = { userId: string; sv: number; exp: number };

// ログアウト・パスワード変更・無効化・期限切れの後は false
async function isSessionAlive({ userId, sv, exp }: SocketSession) {
  if (exp * 1000 <= Date.now()) return false;
  const user = await prisma.user.findUnique({
    where: { id: userId },
    select: { isActive: true, sessionVersion: true },
  });
  return user?.isActive === true && user.sessionVersion === sv;
}

// 受け取る側も毎回確かめ、切れた接続には送らずに切る
async function emitToValid(rooms: string | string[], event: string, payload: unknown) {
  if (!io) return;
  const sockets = await io.in(rooms).fetchSockets();
  await Promise.all(
    sockets.map(async (target) => {
      try {
        if (await isSessionAlive(target.data)) target.emit(event, payload);
        else target.disconnect(true);
      } catch (error) {
        console.error('[Socket] Auth error:', error);
      }
    })
  );
}

export function initializeSocket(httpServer: HTTPServer) {
  io = new Server(httpServer, {
    cors: {
      origin: process.env.NEXT_PUBLIC_APP_URL || 'http://localhost:3000',
      methods: ['GET', 'POST'],
      credentials: true, // Cookie を受け取る
    },
  });

  // 接続の前に、Cookie の session(JWT)を確かめる。
  // ブラウザが送る userId は書き換えられるので、本人の判定に使わない。
  io.use(async (socket, next) => {
    // ここで例外を受けないと、DB の読み取りの失敗でサーバーが止まる
    try {
      const token = /(?:^|;\s*)session=([^;]+)/.exec(
        socket.handshake.headers.cookie ?? ''
      )?.[1];
      const session = token ? await verifySessionToken(token) : null;
      const user = session
        ? await prisma.user.findUnique({
            where: { id: session.userId },
            select: { isActive: true, sessionVersion: true },
          })
        : null;

      // ログアウトやパスワード変更の前に発行された JWT は sessionVersion が合わない
      if (!session || !user?.isActive || user.sessionVersion !== session.sv) {
        return next(new Error('ログインが必要です'));
      }

      socket.data.userId = session.userId;
      socket.data.sv = session.sv;
      socket.data.exp = session.exp;
      next();
    } catch (error) {
      console.error('[Socket] Auth error:', error);
      next(new Error('接続の確認に失敗しました'));
    }
  });

  io.on('connection', (socket: ServerSocket) => {
    const userId: string = socket.data.userId;

    console.log(`[Socket] User ${userId} connected`);

    // 接続した後も、イベントを受けるたびに確かめる
    socket.use(async (_event, next) => {
      try {
        if (await isSessionAlive(socket.data)) return next();
        socket.disconnect(true);
      } catch (error) {
        console.error('[Socket] Auth error:', error);
        socket.emit('error', { message: '接続の確認に失敗しました' });
      }
    });

    // ユーザーを "online" ルームに追加
    socket.join(`user:${userId}:online`);
    socket.join('global'); // 全ユーザー向け

    // コメント投稿イベント
    socket.on('comment:create', async (data) => {
      try {
        // 中身の無い送信もここで断る
        const { taskId, content } = createCommentSchema.parse(data);

        // 保存の前に、このタスクにコメントしてよい人か確かめる(Day 12 の comment.create と同じ条件)
        const task = await prisma.task.findUnique({
          where: { id: taskId },
          select: { project: { select: { members: { select: { userId: true, role: true } } } } },
        });
        const members = task?.project.members ?? [];
        const me = members.find((m) => m.userId === userId);

        if (!me || !hasPermission(me.role, 'canEdit')) {
          socket.emit('error', { message: 'このタスクにコメントする権限がありません' });
          return;
        }

        // コメント保存(API経由も可)
        const comment = await prisma.comment.create({
          data: {
            content,
            taskId,
            userId,
          },
          include: {
            user: { select: { id: true, name: true, avatar: true } },
          },
        });

        // 今のプロジェクトのメンバーに通知
        await emitToValid(
          members.map((m) => `user:${m.userId}:online`),
          'comment:created',
          { comment, taskId }
        );

        // クライアントへ確認
        socket.emit('comment:created:success', { comment });
      } catch (error) {
        socket.emit('error', { message: 'コメント作成に失敗しました' });
      }
    });

    // ユーザーのオンライン状態を通知
    socket.on('user:online', async () => {
      const user = await prisma.user.findUnique({
        where: { id: userId },
        select: { id: true, name: true, avatar: true },
      });

      if (user) {
        // 他のすべてのクライアントに通知
        await emitToValid('global', 'user:online', user);
      }
    });

    // 接続解除時
    socket.on('disconnect', () => {
      void emitToValid('global', 'user:offline', userId);
      console.log(`[Socket] User ${userId} disconnected`);
    });
  });

  return io;
}

export function getIO() {
  return io;
}
```

Next.js の `npm run dev` だけでは Socket.io が動きません。Next.js と Socket.io を同じ 3000 番で動かすサーバーを作ります。

```typescript
// filepath: server.ts (プロジェクトの直下)
import { createServer } from 'node:http';
import next from 'next';

const app = next({ dev: process.env.NODE_ENV !== 'production' });
const handle = app.getRequestHandler();

app.prepare().then(async () => {
  // socket.ts は next/headers を使うファイルを読み込むので、Next.js の準備の後に読み込む
  const { initializeSocket } = await import('./src/server/socket');
  const server = createServer((req, res) => void handle(req, res));
  initializeSocket(server);
  server.listen(3000, () => console.log('> http://localhost:3000'));
});
```

```bash
# この章からは npm run dev の代わりに、こちらで起動する
npx tsx server.ts
```

---

#### Step 1.2: Socket.io クライアント実装(所要時間:13分)

**このステップで学ぶこと**: フロント側でのソケット接続。

**なぜ必要?**: サーバーとの通信路を確立。イベントを送受信。

**コードの仕組み解説**:

```typescript
// filepath: src/lib/socket.ts
import { io, Socket } from 'socket.io-client';

let socket: Socket | null = null;

export function connectSocket() {
  if (socket?.connected) return socket;

  socket = io(process.env.NEXT_PUBLIC_APP_URL || 'http://localhost:3000', {
    withCredentials: true, // 本人はサーバーが Cookie から決める
    reconnection: true,
    reconnectionDelay: 1000,
    reconnectionDelayMax: 5000,
    reconnectionAttempts: 5,
  });

  socket.on('connect', () => {
    console.log('[Socket] Connected to server');
    socket?.emit('user:online');
  });

  socket.on('disconnect', () => {
    console.log('[Socket] Disconnected from server');
  });

  socket.on('error', (error) => {
    console.error('[Socket] Error:', error);
  });

  return socket;
}

export function disconnectSocket() {
  if (socket?.connected) {
    socket.disconnect();
  }
  socket = null;
}

export function getSocket() {
  return socket;
}
```

```typescript
// filepath: src/component/socket-provider.tsx
'use client';

import { useEffect } from 'react';
import { api } from '@/trpc/react';
import { connectSocket, disconnectSocket } from '@/lib/socket';

export function SocketProvider({ children }: { children: React.ReactNode }) {
  const { data: session } = api.auth.getSession.useQuery();

  useEffect(() => {
    if (session?.user) {
      connectSocket();
    }

    return () => {
      disconnectSocket();
    };
  }, [session?.user?.id]);

  return <>{children}</>;
}
```

配布済みの `src/app/providers.tsx` で、`TRPCReactProvider` の内側に置きます。

```typescript
// filepath: src/app/providers.tsx
'use client';

import { Toaster } from 'react-hot-toast';
import { SocketProvider } from '@/component/socket-provider';
import { TRPCReactProvider } from '@/trpc/react';

export function Providers({ children }: { children: React.ReactNode }) {
  return (
    <TRPCReactProvider>
      <SocketProvider>{children}</SocketProvider>
      <Toaster />
    </TRPCReactProvider>
  );
}
```

---

### Part 2: リアルタイムコメント(20分)

#### Step 2.1: コメント投稿・リアルタイム受信(所要時間:10分)

**このステップで学ぶこと**: WebSocket でコメントを、プロジェクトのメンバーにリアルタイムで配信。

**なぜ必要?**: 複数人が同じタスクを見ている場合、コメント投稿直後にほかのメンバーの画面に表示される。

**コードの仕組み解説**:

```typescript
// filepath: src/app/dashboard/tasks/[id]/page.tsx
'use client';

import { useEffect, useState } from 'react';
import { useParams } from 'next/navigation';
import { Box, Typography, TextField, Button } from '@mui/material';
import { getSocket } from '@/lib/socket';
import { api } from '@/trpc/react';

// サーバーが comment:created で送るコメントの形
interface RealtimeComment {
  id: string;
  content: string;
  user: { id: string; name: string | null; avatar: string | null };
}

export default function TaskDetailPage() {
  const taskId = useParams().id as string;
  const [comments, setComments] = useState<RealtimeComment[]>([]);
  const [newComment, setNewComment] = useState('');

  const { data: task } = api.task.getById.useQuery({ id: taskId });
  const createComment = api.comment.create.useMutation();

  // WebSocket イベントリスナー
  useEffect(() => {
    const socket = getSocket();
    if (!socket) return;

    // サーバーからのコメント受信
    socket.on('comment:created', ({ comment, taskId: receivedTaskId }) => {
      if (receivedTaskId === taskId) {
        // このタスクへのコメントなら、UIに追加
        setComments((prev) => [...prev, comment]);
      }
    });

    return () => {
      socket.off('comment:created');
    };
  }, [taskId]);

  const handlePostComment = async () => {
    if (!newComment.trim()) return;

    try {
      // API経由でコメント作成(tRPC)
      await createComment.mutateAsync({
        taskId,
        content: newComment,
      });

      // WebSocket で通知(オプション)
      // const socket = getSocket();
      // socket?.emit('comment:create', {
      //   taskId,
      //   content: newComment,
      // });

      setNewComment('');
    } catch (error) {
      console.error('Failed to create comment:', error);
    }
  };

  return (
    <Box>
      {/* ... タスク詳細 ... */}

      {/* コメント欄 */}
      <Box>
        {comments.map((comment) => (
          <Box key={comment.id}>
            <Typography>{comment.user.name}</Typography>
            <Typography>{comment.content}</Typography>
          </Box>
        ))}
      </Box>

      <TextField
        value={newComment}
        onChange={(e) => setNewComment(e.target.value)}
        placeholder='コメントを入力...'
      />

      <Button onClick={handlePostComment}>投稿</Button>
    </Box>
  );
}
```

---

#### Step 2.2: コメント削除・リアルタイム同期(所要時間:10分)

**このステップで学ぶこと**: 削除も WebSocket で通知。

**なぜ必要?**: 誰かが削除したコメントは、メンバーの画面から消える。

**コードの仕組み解説**:

```typescript
// filepath: src/server/socket.ts (追加)
io.on('connection', (socket: ServerSocket) => {
  // ... 既存コード ...

  // コメント削除イベント
  socket.on('comment:delete', async (data) => {
    try {
      const { commentId } = deleteCommentSchema.parse(data);

      const comment = await prisma.comment.findUnique({
        where: { id: commentId },
        select: {
          userId: true,
          taskId: true,
          task: {
            select: {
              project: { select: { members: { select: { userId: true, role: true } } } },
            },
          },
        },
      });

      const members = comment?.task.project.members ?? [];
      const me = members.find((m) => m.userId === userId);

      // 自分のコメントで、今も編集権限がある人だけが削除できる
      if (comment?.userId === userId && me && hasPermission(me.role, 'canEdit')) {
        // 削除実行
        await prisma.comment.delete({ where: { id: commentId } });

        // 今のプロジェクトのメンバーにだけ通知する(送られた taskId は使わない)
        await emitToValid(
          members.map((m) => `user:${m.userId}:online`),
          'comment:deleted',
          { commentId }
        );

        socket.emit('comment:deleted:success');
      }
    } catch (error) {
      socket.emit('error', { message: '削除に失敗しました' });
    }
  });
});
```

```typescript
// フロント側
useEffect(() => {
  const socket = getSocket();
  if (!socket) return;

  socket.on('comment:deleted', ({ commentId }) => {
    setComments((prev) => prev.filter((c) => c.id !== commentId));
  });

  return () => {
    socket.off('comment:deleted');
  };
}, []);
```

---

### Part 3: プレゼンス・オンライン状態(15分)

#### Step 3.1: ユーザーのオンライン状態表示(所要時間:15分)

**このステップで学ぶこと**: 誰がオンラインか表示。

**なぜ必要?**: チームメンバーが今オンラインか一目で分かる。

**コードの仕組み解説**:

```typescript
// filepath: src/component/online-users.tsx
'use client';

import { useEffect, useState } from 'react';
import { Box, Avatar, Tooltip, AvatarGroup } from '@mui/material';
import { getSocket } from '@/lib/socket';

interface OnlineUser {
  id: string;
  name: string;
  avatar: string | null;
}

export function OnlineUsers() {
  const [onlineUsers, setOnlineUsers] = useState<OnlineUser[]>([]);

  useEffect(() => {
    const socket = getSocket();
    if (!socket) return;

    // ユーザーがオンラインになった
    socket.on('user:online', (user: OnlineUser) => {
      setOnlineUsers((prev) => {
        const exists = prev.find((u) => u.id === user.id);
        if (!exists) {
          return [...prev, user];
        }
        return prev;
      });
    });

    // ユーザーがオフラインになった
    socket.on('user:offline', (userId: string) => {
      setOnlineUsers((prev) => prev.filter((u) => u.id !== userId));
    });

    return () => {
      socket.off('user:online');
      socket.off('user:offline');
    };
  }, []);

  return (
    <Box>
      <AvatarGroup max={5}>
        {onlineUsers.map((user) => (
          <Tooltip key={user.id} title={user.name}>
            <Avatar
              src={user.avatar || undefined}
              sx={{ border: '2px solid #4caf50' }} // 緑の枠でオンライン状態
            />
          </Tooltip>
        ))}
      </AvatarGroup>
    </Box>
  );
}
```

```typescript
// ダッシュボードに表示
export default function Dashboard() {
  return (
    <Box>
      <Typography variant='h5'>オンラインメンバー</Typography>
      <OnlineUsers />
    </Box>
  );
}
```

---

## ✅ 今日の成果

以下の内容を実装できたことを確認:

1. **WebSocket サーバー**
   - [ ] Socket.io セットアップ
   - [ ] イベント処理(comment:create, user:online)
   - [ ] ルーム管理(user:xxx:online)

2. **WebSocket クライアント**
   - [ ] connectSocket で接続
   - [ ] イベントリスナー登録
   - [ ] 自動再接続

3. **リアルタイム更新**
   - [ ] コメント投稿・受信
   - [ ] コメント削除・同期
   - [ ] オンライン状態表示

---

## まとめ

- **WebSocket**: サーバー ↔ クライアント の双方向通信
- **Socket.io**: WebSocket のラッパー(フォールバック対応)
- **ルーム**: user:xxx:online で特定ユーザーに送信
- **本人の確認**: userId はサーバーがセッションから決め、投稿と削除のたびに権限を確かめる
- **イベント**: comment:created, user:online など
- **再接続**: 自動的に再接続(reconnectionAttempts)

次回(Day 17)は テスト実装・Vitest + Playwright です。
