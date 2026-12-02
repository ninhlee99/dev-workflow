<img alt="dev-workflow" src="./assets/logo/logo-light.svg" width="200">

# dev-workflow

[![Version](https://img.shields.io/badge/version-0.4.0-blue)](CHANGELOG.md)
[![License: MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)
[![Hosts](https://img.shields.io/badge/hosts-Claude%20%7C%20Cursor%20%7C%20Codex%20%7C%20Antigravity-purple)](#クイックスタート)

[English](README.md) · [Tiếng Việt](README.vi.md) · **[日本語](README.ja.md)**

Claude Code、Cursor、Codex、Antigravity向けの**要件ファーストのAI開発ワークフロー**: 明確な仕様 → 人によるconfirm → TDD → 機械検証済みエビデンス → 安全なship。

## なぜ dev-workflow なのか？

ガードレールがないAIコーディングは、ビジネスルールの見落とし、要件からの逸脱、テストの証拠なしでの「完了」報告を起こしがちです。

`dev-workflow` は重要なチェックポイントで開発者が主導権を握れるようにします:

- **実装前に確認**: AIが先に仕様とコードベースを分析し、明示的なサインオフ（`CONFIRM G3: <名前>`）を待ちます。
- **根拠なき「完了」を禁止**: 決定論的なゲートチェックが実際のgit diff、テスト実行、CI/junitエビデンスを検証し、AIの自己申告 `PASS` を許しません。
- **中立なレビューと監査**: diffを独立してレビューし、ship前に意味論的な整合性をチェックします。

## クイックスタート

### 1. インストール

```bash
git clone https://github.com/ninhlee99/dev-workflow.git
cd dev-workflow
bash install.sh          # デフォルトはClaude Code; --cursor, --codex, --agy, --all を指定可能
```

> Claude Code内から直接インストールする場合: `/plugin marketplace add https://github.com/ninhlee99/dev-workflow` → `/plugin install dev-workflow@dev-workflow-marketplace` → `/reload-plugins`。
> 各hostの詳細なインストール・更新・アンインストール手順: [docs/INSTALL.md](./docs/INSTALL.md)。

### 2. プロジェクトで実行

```text
/dev-workflow TICKET-123 https://tracker/TICKET-123
```

トラッカーURLなしでも実行できます:

```text
/dev-workflow ログインAPIにレート制限を追加する
```

新しいコードベースで初めて使う場合は、最初のチケットの前に `/dev-workflow:learning` でドメイン知識を構築してください。

## 仕組み

`/dev-workflow`（`:start` のエイリアス）が日々の唯一のエントリーポイントです。一度だけ分析し、一度だけ確認事項を質問し、あなたのconfirm後に実装・レビュー・テストを最初の本当の停止点まで自動で進めます。

```mermaid
%%{init: {"flowchart": {"curve": "basis", "nodeSpacing": 40, "rankSpacing": 55}}}%%
flowchart LR
    start(["/dev-workflow"]):::fast --> spec("spec → clarify<br/>→ confirm → plan"):::default --> build("build"):::fast --> review("review / fix"):::default --> test("test"):::default --> ship("ship → audit"):::gate
    start -. "軽微なP2修正" .-> build

    classDef default fill:#f9fafb,stroke:#d1d5db,stroke-width:1px,color:#1f2937,rx:12,ry:12;
    classDef fast fill:#5eead4,stroke:#0d9488,stroke-width:2px,color:#134e4a;
    classDef gate fill:#fcd34d,stroke:#b45309,stroke-width:2px,color:#78350f;
    linkStyle default stroke:#d1d5db,stroke-width:1.5px
```

- **軽微なP2修正（Trivial）** は直接 `build` へ進みます（条件は [USER-GUIDE.ja.md §3.2](./docs/USER-GUIDE.ja.md#32-チケットを開始する) を参照）。
- **大規模 / epicなリクエスト** は `/dev-workflow:decompose` から開始し、独立した子チケットに分割してから各子チケットでこのフローを実行します。

## 主なコマンド

### 日常的に使うコマンド

| コマンド | 用途 |
|---------|------|
| `/dev-workflow <ticket>` | チケットの開始から完了まで一貫して実行（`:start`） |
| `/dev-workflow:decompose` | epicや複数パートの要件を子チケットに分割 |
| `/dev-workflow:learning` | 新しいプロジェクトのドメイン知識をインデックス化 |
| `/dev-workflow:coaching` | チケット外でビジネスルールを教える・修正する |
| `/dev-workflow:status` | プロジェクトの準備状態・ゲート・次の推奨ステップを確認 |
| `/dev-workflow:clean` | 完了したチケットのworklogをアーカイブ |

### ステージ単位（手動実行時）

`:spec` → `:clarify` → `:confirm` → `:plan` → `:build` → `:review` / `:fix` → `:test` → `:ship` → `:audit`（および `:check`・`:feedback`）。
全19コマンドと引数のリファレンス: [docs/USER-GUIDE.ja.md §4](./docs/USER-GUIDE.ja.md#4-コマンド早見表)。

## リスクレーンとゲート

すべてのチケットには検証の厳密さを決めるRiskティアが割り当てられ、10個の構造的ゲート（**G0–G9**）と最終的な意味論的 **AUDIT** によって強制されます:

| Risk | 対象範囲 | 強制レベル |
|------|---------|-----------|
| **P0** | 認証、決済、データマイグレーション、セキュリティ | 厳格なゲート + セキュリティレビュー + 人による厳密なサインオフ |
| **P1** | コアビジネスロジック・主要機能 | 厳格なゲート + 完全なテスト・レビューフロー |
| **P2** | 軽微なUI、ドキュメント、局所的な小修正 | 高速パス（Trivialなら `build` へ直行可） |

ゲート一覧は [USER-GUIDE.ja.md §6](./docs/USER-GUIDE.ja.md#6-gateg0g9--audit一覧)、正式な仕様は [references/risk.md](./references/risk.md) および [references/stage-contract.md](./references/stage-contract.md) を参照してください。

## ドキュメント

| ガイド | 内容 |
|-------|------|
| **[docs/USER-GUIDE.ja.md](./docs/USER-GUIDE.ja.md)** | 日々の使い方: セットアップ、confirmフレーズ、worklog、ゲート、パイロット |
| [docs/INSTALL.md](./docs/INSTALL.md) | インストール、更新、アンインストール、host別パス |
| [MARKETPLACE.md](./MARKETPLACE.md) | host別マーケットプレイス設定とsmoke test |

**プロジェクト・コントリビューター向け:** [STRUCTURE.md](./STRUCTURE.md) · [CONTRIBUTING.md](./CONTRIBUTING.md) · [CHANGELOG.md](./CHANGELOG.md) · [SECURITY.md](./SECURITY.md) · [CODE_OF_CONDUCT.md](./CODE_OF_CONDUCT.md) · [references/](./references/)

## ライセンス

[MIT](LICENSE)
