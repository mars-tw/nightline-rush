// Static, tracker-free support and privacy pages for Nightline Rush.
const contact='<a href="mailto:support@example.invalid?subject=Nightline%20Rush">support@example.invalid</a>'
const cn=`<h1>夜線競速</h1>
<p>遊戲支援與廣告問題請來信 ${contact}。請附上手機型號、iOS 版本、發生時間及遊戲畫面，請勿提供密碼或驗證碼。</p>
<h2>怎麼開始比賽？</h2>
<p>點「離線試駕」就能直接上路。若要儲存車庫或參加連線賽事，請在 iOS 設定登入 Game Center，再回到遊戲登入。多人賽等待約 25 秒後，空位由電腦車手補上。</p>
<h2>看完廣告，限定券還沒入帳？</h2>
<p>請稍候再開啟「收藏」。每次看完廣告並通過驗證可領 1 張限定券，每天最多 5 張，兩次間隔至少 120 秒。沒有廣告可看時仍可繼續比賽。抽卡前可在卡池查看機率和保底進度。券和道具不能轉售、轉讓或兌現。</p>
<p>遇到不適當的廣告，請到「設定」→「隱私權與廣告檢舉」→「回報不當廣告」。也可以來信提供廣告內容與出現時間。</p>`
const en=`<h1>Nightline Rush</h1><p>For help with gameplay or ads, email ${contact}. Include the time, device, iOS version and a screenshot. Never send passwords or verification codes.</p>
<h2>Getting started</h2><p>Choose Practice offline to race immediately. Sign in to Game Center in iOS Settings to save your garage and race online. AI drivers fill open spots after about 25 seconds.</p>
<h2>Missing a ticket?</h2><p>Wait a moment, then reopen Collection. Each completed and verified ad earns one ticket, up to five per day, at least 120 seconds apart. Ads are optional. Rates and guarantees are shown before each draw. Tickets and items cannot be sold, transferred or redeemed for cash.</p>
<p>To report an inappropriate ad, open Settings → Privacy / Report ad → Report inappropriate ad, or email us a description and the time it appeared.</p>`
const zhPolicy=`<h1>夜線競速隱私權政策</h1><p>生效日期為 2026 年 12 月 16 日。聯絡信箱為 ${contact}。</p>
<h2>遊戲進度和連線</h2><p>離線試駕不建立雲端車庫。登入後，我們會向 Apple 驗證 Game Center 身分，將經雜湊處理的玩家識別碼、車庫、改裝、獎勵、進度和賽事紀錄存放在 Cloudflare。服務會處理 IP 位址以傳送請求及維護安全。參賽者透過 Game Center 交換連線識別碼、出賽車輛、按鍵和賽事資料，以同步比賽及驗證結果。賽季榜顯示縮短的玩家代碼與成績。</p>
<h2>廣告與選擇</h2><p>Google 的同意管理工具會在啟動時確認所在地區的隱私設定。選擇觀看獎勵廣告時，遊戲向 Google AdMob 要求非個人化廣告。Google 可能處理 IP 推估的概略位置、裝置識別碼、廣告曝光和互動、效能及當機診斷資料，用於廣告投放、分析、防詐及改善服務。遊戲不要求跨 App 追蹤授權，不出售玩家資料。</p><p>我們會向 Google 提供簽署過的獎勵驗證碼，內含經雜湊的玩家代碼、單次識別碼及時間。Google 回傳交易資訊供我們驗證發券。廣告檢舉會記錄玩家代碼、時間和廣告單元。你可在「設定」→「隱私權與廣告檢舉」調整適用地區的隱私偏好，或直接略過廣告。</p>
<h2>保存與刪除</h2><p>「設定」→「刪除玩家資料」可永久刪除本遊戲的線上車庫、進度和檢舉紀錄。防止重複發券的交易紀錄保留 30 天後進入清理程序。刪除遊戲資料不會刪除 Apple 帳號。若要查詢、更正、刪除資料或有兒少隱私疑慮，請聯絡我們。客服信件僅用來處理來信事項，在不再需要時刪除。資料可能在所在地以外處理。第三方服務的資料保存及權利請參閱下方政策。</p>`
const enPolicy=`<h1>Nightline Rush privacy policy</h1><p>Effective December 16, 2026. Contact ${contact}.</p>
<h2>Game saves and multiplayer</h2><p>Offline practice does not create a cloud garage. When you sign in, Apple verifies your Game Center identity. We use Cloudflare to store a hashed player ID, garage, tuning, rewards, progress and race records. Servers process IP addresses for routing and security. Racers exchange session IDs, car details, controls and race data through Game Center for synchronization and result verification. Seasonal rankings show shortened player codes and times.</p>
<h2>Optional advertising</h2><p>Google's consent tool checks regional privacy requirements at launch. If you opt into a rewarded ad, we request non-personalized ads from Google AdMob. Google may process IP-derived coarse location, device IDs, ad impressions, interactions, performance data and crash logs for advertising, analytics, fraud prevention and service improvement. We do not request cross-app tracking permission or sell player data.</p><p>Google receives a signed reward reference containing a hashed player ID, one-time identifier and timestamps. Google returns transaction details so we can verify and grant the ticket. Ad reports record your player code, time and ad unit. Use Settings → Privacy / Report ad for regional privacy choices or skip ads altogether.</p>
<h2>Retention and deletion</h2><p>Use Settings → Delete data to permanently erase your cloud garage, progress and reports. Anti-duplicate transaction records become eligible for cleanup after 30 days. Deletion does not remove your Apple account. Email us for access, correction, deletion or children's privacy concerns. We use support email only to handle requests and delete it when no longer needed. Data may be processed outside your region. The third-party policies below describe their retention and privacy controls.</p>`
export function publicPage(url){
 const path=url.pathname
 if(path==='/app-ads.txt')return new Response('google.com, pub-0000000000000000, DIRECT, f08c47fec0942fa0\n',{headers:{'Content-Type':'text/plain; charset=utf-8'}})
 if(!['/','/privacy','/support'].includes(path))return
 const privacy=path==='/privacy',english=url.searchParams.get('lang')==='en'
 const a=privacy?zhPolicy:cn,b=privacy?enPolicy:en
 const links='<p><a href="https://policies.google.com/privacy">Google</a> · <a href="https://www.apple.com/legal/privacy/">Apple</a> · <a href="https://www.cloudflare.com/privacypolicy/">Cloudflare</a></p>'
 return new Response(`<!doctype html><html lang="${english?'en':'zh-Hant'}"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Nightline Rush · ${privacy?'Privacy 隱私權':'Support 遊戲支援'}</title><style>body{background:#081123;color:#e6ecf5;margin:0 auto;padding:32px 6vw 72px;max-width:740px;font:17px/1.8 system-ui}nav{display:flex;gap:20px;flex-wrap:wrap}h1{line-height:1.23;color:#d5fa43}h2{font-size:1.16em;margin-top:2em}a{color:#75ecfa}hr{margin:54px 0;border:1px solid #273952}</style><nav><b>NR ///</b><a href="/support?lang=${english?'en':'zh'}">支援 Support</a><a href="/privacy?lang=${english?'en':'zh'}">隱私權 Privacy</a><a href="?lang=${english?'zh':'en'}">${english?'繁體中文':'English'}</a></nav><main>${english?b:a}${privacy?links:''}<hr><section lang="${english?'zh-Hant':'en'}">${english?a:b}${privacy?links:''}</section></main></html>`,{headers:{'Content-Type':'text/html; charset=utf-8','Content-Security-Policy':"default-src 'none'; style-src 'unsafe-inline'; base-uri 'none'; frame-ancestors 'none'",'Cache-Control':'public, max-age=300'}})
}
