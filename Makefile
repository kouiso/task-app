.PHONY: zip-export zip-list zip-clean pdf-single pdf-all pdf-clean book-pdf book-pdf-one book-pdf-test book-pdf-verify book-pdf-clean snapshot-verify snapshot-test

# 商品PDFの章間リンクが指す配布先（PDF名→Drive URL）。リポジトリ管理下の
# 正本を既定にして、CI や clone 直後でも make book-pdf がそのまま組めるようにする。
# 環境変数で上書きすれば別の配布先JSONにも切り替えられる。
export PDF_BOOK_LINK_MAP ?= scripts/pdf-book/pdf-link-map.json

# ============================================
# 写経ビルド検査（読者がその日まで写した手元を組み直す）
# ============================================

# 30日ぶんのツリーを組み直して、型検査と build が通るかを見る。
#
# Postgres が要る。しかも**待ち受けポートは 25532 でなければならない**。
# build_day_snapshots.py は組んだツリーへ .env.example をそのまま .env として複写し、
# そこに書いてある DATABASE_URL が localhost:25532 を指しとるからや。別のポートで
# 立てると build が DB へ届かず、道具はそれを「DB の無い機械」と見なして SKIP にする。
# SKIP は exit 0 で返るので、**何も検証してへんのに緑で通る。**
#
#   docker run -d --name snap-db -p 25532:5432 \
#     -e POSTGRES_USER=user -e POSTGRES_PASSWORD=password -e POSTGRES_DB=taskapp \
#     postgres:16-alpine
snapshot-verify:
	@python3 scripts/curriculum-qa/build_day_snapshots.py --all --verify

# 判定境界を固定する退行テスト（DB も Node も要らない）
snapshot-test:
	@python3 scripts/curriculum-qa/test_build_day_snapshots.py

# ============================================
# 商品PDF生成（Vivliostyle・1日1冊の分冊）
# ============================================

# 全36本を組む（day 30本 + 目次・ロードマップ・付録4本）
book-pdf:
	@python3 scripts/pdf-book/build_pdf_book.py

# 1本だけ組む
# 使用例: make book-pdf-one FILE="material/30days-curriculum/day01_開発環境を整えて、初めてのアプリを動かそう.md"
book-pdf-one:
ifndef FILE
	$(error FILE を指定してください。例: make book-pdf-one FILE="material/30days-curriculum/day01_開発環境を整えて、初めてのアプリを動かそう.md")
endif
	@python3 scripts/pdf-book/build_pdf_book.py "$(FILE)"

# 検査とリンク変換の退行テスト（npm install済み。PDFとpopplerは不要）
book-pdf-test:
	@python3 -m unittest discover -s scripts/pdf-book -p test_book_links.py
	@python3 scripts/pdf-book/test_check_pdf_book.py
	@python3 scripts/pdf-book/test_check_page_layout.py
	@python3 scripts/pdf-book/test_code_wrap.py
	@python3 scripts/pdf-book/test_build_receipt.py
	@python3 scripts/pdf-book/test_release_manifest.py
	@python3 scripts/pdf-book/test_code_wrap_dedent.py
	@python3 scripts/pdf-book/test_inline_layout.py
	@python3 scripts/pdf-book/test_inline_layout_css.py
	@python3 scripts/pdf-book/test_table_latin.py
	@python3 scripts/pdf-book/test_inline_break.py
	@python3 scripts/pdf-book/test_check_inline_break.py
	@python3 scripts/pdf-book/test_table_structure.py
	@python3 scripts/pdf-book/test_table_layout_override.py
	@python3 scripts/pdf-book/test_table_build.py
	@python3 scripts/pdf-book/test_verify_pdf_copy.py
	@python3 scripts/pdf-book/test_breakable_code.py
	@python3 scripts/pdf-book/test_mermaid_caption.py
	@python3 scripts/pdf-book/test_cjk_soft_breaks.py
	@python3 scripts/pdf-book/test_find_browser.py
	@python3 scripts/pdf-book/test_keep_next.py
	@python3 scripts/pdf-book/test_relabel_tsx_fences.py
	@python3 scripts/pdf-book/test_table_cell_pipe_unescape.py
	@python3 scripts/pdf-book/test_coretext_font_register.py
	@python3 scripts/pdf-book/test_mise_data_dir.py

# 出力が商品として出せる状態かを見る
# 中身（空白ページ・書体・目次・コード欠け）→ 紙面（はみ出し・重なり・潰れた列・写真・端切れ）→ コードの写経安全性（長行の折り返しで文字が失われないか）
book-pdf-verify: book-pdf-test
	@python3 scripts/pdf-book/check_pdf_book.py
	@python3 scripts/pdf-book/check_page_layout.py
	@python3 scripts/pdf-book/check_inline_break.py
	@python3 scripts/pdf-book/verify_pdf_copy.py

book-pdf-clean:
	rm -rf dist/pdf/ dist/.pdf-book-build/
	@echo "✅ 商品PDF削除完了"

# ============================================
# PDF生成（旧経路・当面併存）
# ============================================

# 単一MarkdownをPDF化
# 使用例: make pdf-single FILE=material/30days-curriculum/day01_開発環境を整える.md
# PDF自動で開く: make pdf-single FILE=... OPEN=1
pdf-single:
	@bash scripts/generate_pdf.sh single "$(FILE)" "$(OPEN)"

# 全DayをPDF化（OPEN=1で最後のファイルを開く）
pdf-all:
	@bash scripts/generate_pdf.sh all "$(OPEN)"

# PDF削除
pdf-clean:
	rm -rf material/pdf/
	@echo "✅ PDF削除完了"

# ============================================
# ZIP配布
# ============================================

# プレゼント配布用ZIP作成
# src/server/api/routers/project.ts は Day 09〜12 で受講生が自分で書く対象のため配布しない。
# 完成品の root.ts(project登録済み)をそのまま含めるとビルドが壊れるので、
# zip作成の間だけ Day 08 終了時点の root.ts(auth のみ)に差し替え、完了後に元へ戻す。
zip-export:
	mkdir -p dist
	rm -f dist/task-app.zip
	@if [ -f scripts/_server-base/root.ts ]; then \
		cp src/server/api/root.ts /tmp/task-app-root-ts-backup.ts; \
		cp scripts/_server-base/root.ts src/server/api/root.ts; \
	fi
	zip -r dist/task-app.zip . \
		-x@.gitignore \
		-x "node_modules/*" \
		-x ".git/*" \
		-x ".github/*" \
		-x ".claude/*" \
		-x ".agents/*" \
		-x "AGENTS.md" \
		-x ".gemini/*" \
		-x ".devcontainer/*" \
		-x ".docker/schemaspy/*" \
		-x ".husky/*" \
		-x ".huskyrc" \
		-x ".vscode/*" \
		-x ".next/*" \
		-x "dist/*" \
		-x "e2e/*" \
		-x "playwright.config.ts" \
		-x "lint-staged.config.js" \
		-x "material/*" \
		-x "prompt/*" \
		-x "spec/*" \
		-x "playwright-report/*" \
		-x "test-results/*" \
		-x "*__pycache__*" \
		-x "Makefile" \
		-x "renovate.json" \
		-x "edu-creator/*" \
		-x "edu-config.yaml" \
		-x "talk.md" \
		-x "src/server/api/routers/project.ts" \
		-x "scripts/_server-routers/project.ts" \
		|| { [ -f /tmp/task-app-root-ts-backup.ts ] && mv /tmp/task-app-root-ts-backup.ts src/server/api/root.ts; exit 1; }
	@if [ -f /tmp/task-app-root-ts-backup.ts ]; then \
		mv /tmp/task-app-root-ts-backup.ts src/server/api/root.ts; \
	fi
	zip -u dist/task-app.zip .env.example
	@echo ""
	@echo "============================================"
	@echo "dist/task-app.zip を作成しました"
	@echo "============================================"

# ZIP内容の確認
zip-list:
	@if [ -f dist/task-app.zip ]; then \
		unzip -l dist/task-app.zip; \
	else \
		echo "dist/task-app.zip が見つかりません"; \
		echo "make zip-export を実行してください"; \
	fi

# ZIP削除
zip-clean:
	rm -f dist/task-app.zip
	@echo "dist/task-app.zip を削除しました"
