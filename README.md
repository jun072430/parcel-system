# 社區包裹管理（Cloudflare Workers + D1）

## 專案結構

```text
wrangler.toml
schema.sql
src/worker.js
public/index.html
public/manifest.webmanifest
```

## 首次部署

1. 安裝 Cloudflare Wrangler CLI，登入 Cloudflare。
2. 建立 D1 資料庫：`npx wrangler d1 create community-parcel`。把輸出的資料庫 ID 填入 `wrangler.toml` 的 `database_id`。
3. 套用空白 schema：`npx wrangler d1 execute community-parcel --remote --file=./schema.sql`。Schema 僅寫入社區設定列；不會建立假帳號或包裹。此資料表結構含不可變更的 audit log trigger。
4. 設定 Worker secrets：

   ```powershell
   npx wrangler secret put JWT_SECRET
   npx wrangler secret put SETUP_KEY
   ```

   `JWT_SECRET` 請使用至少 32 個不可預測字元；`SETUP_KEY` 為初始化精靈的一次性授權口令。兩者請存放在密碼管理器。

5. 本機預覽可使用 `npx wrangler dev`；部署使用 `npx wrangler deploy`。首次開啟網站會進入初始化精靈，建立社區名稱、三種註冊授權碼及第一位管理員。初始化後再由管理員核發住戶與保全註冊碼。

## 安全與資料注意事項

- 密碼使用 PBKDF2-HMAC-SHA256（100,000 iterations、每筆隨機 salt）衍生雜湊，儲存在 `password_hash`；不使用明文或可逆加密。
- API 使用 HMAC-SHA256 簽章 Bearer token 與角色檢查；帳號審核狀態每次請求均重新查詢 D1。
- 請使用 HTTPS 正式網域；前端 CDN 僅供 Tailwind CSS 與 QRCode.js 靜態程式庫載入，業務資料只經同源 Worker API 傳輸。
- 初始管理員通過初始化精靈建立後，初始化 API 會拒絕再次建立最高管理員。設定授權碼以明文存於 D1，請限制 D1 管理權限並使用高熵授權碼。
- D1 是雲端持久化資料庫。上線前請依社區政策設定 Cloudflare 帳號 MFA、D1 備份／匯出與資料保留程序。
