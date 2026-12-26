# team10 落とし物・捜索願管理アプリ

**team10**（高崎健心・吉留奏梧）

学生が学内の落とし物を検索・捜索願を登録でき、職員が拾得物の登録・引き渡し・捜索願の管理を行える Web アプリケーションです。

---

## 主な機能

### 学生向け機能
- **落とし物一覧・検索**（`/`）
  - 物の名前・特徴・拾得場所（エリア＋詳細場所）・拾得日・カテゴリ・ステータス（受け取り前／受け取り済み）での絞り込み検索
  - 拾得日時順・場所順・カテゴリ順での並び替え
- **捜索願一覧・検索**（`/missing_reports`）
  - 名前・紛失場所・特徴・紛失日・自動採番された管理 ID（`code`）での検索
- **捜索願の登録・削除依頼**（`/missing_report_registration`）
  - 物の名前（39文字以内）・紛失場所・紛失日時・特徴（39文字以内）・カテゴリ・写真（任意）を登録し、連番の ID（`code`）を自動発行
  - 登録済みの捜索願に対する削除依頼（対象 ID・学籍番号10桁・氏名）を送信可能

### 職員向け機能
- **職員ゲート認証・ログイン／新規登録**（`/staff_login`）
  - アクセスパスワード（ゲート認証）を通過後、職員アカウントでのログインまたは新規職員アカウントの登録が可能
- **落とし物登録**（`/lost_item_registration`）
  - 物の名前・拾得場所・拾得日時・特徴・カテゴリ・写真（必須）を登録
  - 登録時、名前・場所・カテゴリ・特徴のキーワードから一致度の高い捜索願候補を提示
- **引き渡し管理・捜索願削除**（`/handover_registration`）
  - 落とし物のステータス変更（`受け取り前` ⇔ `受け取り済み`）、受け取り済み時は受取人の学籍番号（半角数字10桁）・氏名・対応職員・引き渡し日時を記録
  - 学生からの削除依頼の確認および捜索願の削除
- **データ自動削除（保持期限）**
  - `受け取り済み` の落とし物は引き渡しから **30日経過** で自動削除
  - 捜索願は登録から **120日経過** で自動削除

---

## 画面・ルーティング構成

| パス | 概要 |
| --- | --- |
| `/` | 落とし物一覧・検索（ホーム） |
| `/missing_reports` | 捜索願一覧・検索 |
| `/missing_report_registration` | 捜索願登録・削除依頼フォーム |
| `/staff_login` | 職員アクセス認証・ログイン／新規登録 |
| `/lost_item_registration` | 落とし物登録（職員限定） |
| `/handover_registration` | 引き渡し管理・捜索願管理（職員限定） |

---

## データモデル（`db/schema.rb` 準拠）

- **Staff (`staffs`)**
  - `username`, `password_digest`, `role`（デフォルト: `"staff"`）
- **LostItem (`lost_items`)**
  - `name`, `found_place`, `found_at`, `feature`, `category`, `status`, `staff_id`, `handed_over_at`, `recipient_student_number`, `recipient_name`, `handed_over_by_staff_id`, `photo`（Active Storage・必須）
- **MissingReport (`missing_reports`)**
  - `code`（自動採番・一意）, `name`, `lost_place`, `lost_at`, `feature`, `category`, `photo`（Active Storage・任意）
- **DeletionRequest (`deletion_requests`)**
  - `missing_report_id`, `student_number`（10桁）, `name`
- **CodeSequence (`code_sequences`)**
  - `name`, `last_value`（捜索願 ID の連番管理）

※ 場所エリア選択肢：`屋外` / `食堂,familymart` / `1号館` / `2号館` / `3号館` / `4号館`

---

## 技術スタック

- **Ruby**: 3.4.9
- **Framework**: Ruby on Rails 8.1
- **Frontend**: Hotwire (Turbo / Stimulus), Importmap, Propshaft
- **Database**: SQLite3（開発・テスト）／ PostgreSQL（本番 Render）
- **File Upload**: Active Storage + `image_processing`

---

初期ログイン情報
アクセスパスワード abcd1234

Render URL https://team10-9pzw.onrender.com
