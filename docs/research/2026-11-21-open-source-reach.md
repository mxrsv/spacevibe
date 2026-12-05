# SpaceVibe: đưa repo open source đến với người dùng

Ngày: 2026-11-21
Loại: ghi chú nghiên cứu, không phải spec hay plan. Không có quyết định nào của owner trong file này; mọi đề xuất là khuyến nghị dựa trên nguồn đã đọc.
Câu hỏi: làm sao để một repo open source được biết đến và được dùng, áp cho SpaceVibe (app macOS native cho người dùng Claude Code và Codex, phát hành bằng DMG đã notarize trên GitHub Releases, tự cập nhật qua Sparkle, một người bảo trì, chưa launch).

Cách đọc nguồn: mọi luật và cơ chế bên dưới được đọc từ trang của chính chủ kênh trong ngày 2026-11-21. Trích dẫn giữ nguyên tiếng Anh. Ba mức tin cậy:

- **Đọc trực tiếp**: văn bản gốc (docs.github.com, docs.brew.sh, file trong repo GitHub, PDF bài báo). Các câu về ngưỡng Homebrew, luật của awesome-claude-code, luật loại trừ của awesome-macOS và luật tên gọi của Anthropic đã được kiểm lại lần hai bằng cách tải thẳng trang gốc.
- **Qua công cụ tóm tắt trang**: Apple support, AlternativeTo, MacUpdate, Setapp, openalternative, claude.com, openai.com/brand, community.openai.com và một số bài báo đọc qua bản HTML. Ý đúng, nhưng câu chữ cần kiểm lại trước khi trích công khai.
- **Sidebar Reddit**: API luật của Reddit trả 403, nên luật subreddit được đọc từ sidebar hiển thị trên trang. Luật nào không nằm trong sidebar thì chưa đọc được.

Những gì không truy được về nguồn gốc nằm ở mục [Chưa kiểm chứng](#chưa-kiểm-chứng) và [Nguồn không tải được](#nguồn-không-tải-được).

## Kết luận

Tám việc có bằng chứng tốt nhất, xếp theo thứ tự làm cho một người bảo trì trước ngày launch.

| # | Việc | Vì sao đứng ở vị trí này |
| --- | --- | --- |
| 1 | Chọn licence được OSI công nhận và thêm file `LICENSE` | Không có licence thì theo chính GitHub repo chưa phải open source, r/opensource và danh sách open-source-mac-os-apps từ chối, và 64% người được khảo sát coi licence là rất quan trọng khi quyết định dùng. Đây là cổng của mọi kênh mang chữ "open source". |
| 2 | Hoàn thiện bề mặt GitHub: description, topics, social preview, README, release có tên asset cố định | Tìm kiếm repo của GitHub mặc định chỉ đọc tên, description và topics. Đây là phần duy nhất owner kiểm soát hoàn toàn và không tốn lượt đăng nào. |
| 3 | Tạo Homebrew tap riêng ngay, để dành official cask cho sau | Official cask đòi 225 sao khi tự nộp (75 sao nếu người khác nộp) và repo đủ 30 ngày. Tap riêng được Homebrew ghi rõ là đường cho phần mềm chưa đủ ngưỡng, và lượt cài vẫn hiện trong analytics công khai. |
| 4 | Chuẩn bị tài khoản trước vài tuần: Reddit, Hacker News, Product Hunt | Nhiều kênh chặn tài khoản mới: r/ClaudeAI cần karma trên 100, r/macapps cần 200 karma và 60 ngày tuổi, Product Hunt chờ một tuần, Lobsters 70 ngày. Ba post-mortem cho thấy tài khoản mới bị bộ lọc spam nuốt. |
| 5 | Launch ở cộng đồng hẹp đúng đối tượng trước: r/ClaudeAI, thread showcase của r/ClaudeCode, r/codex, Discussions "Show and tell" của `openai/codex` | Luật ở đây cho phép rõ ràng một công cụ miễn phí do chính tác giả làm cho Claude Code hoặc Codex. Bằng chứng first-hand: subreddit nhỏ đúng đối tượng cho nhiều lượt clone hơn kênh rộng. |
| 6 | Một lần Show HN khi bản tải đã chạy được, viết tay hoàn toàn | Bằng chứng đo được mạnh nhất về đột biến sao gắn với Hacker News, nhưng điểm trung vị của một Show HN là 2. Xem đây là vé số có chi phí thấp, không phải kế hoạch. |
| 7 | Sau 14 ngày: nộp vào các danh sách awesome phù hợp | awesome-claude-code đòi repo đủ 14 ngày và đang phát triển, hoặc 100 sao. Chính người giữ danh sách nói nên có người dùng trước rồi mới nộp. |
| 8 | Đo từ ngày đầu: Traffic của GitHub (xuất mỗi 14 ngày), `download_count` của release asset, analytics của Homebrew | GitHub chỉ giữ 14 ngày traffic. Không xuất thì mất dữ liệu để biết kênh nào thật sự đưa người tới. |

Không nên tốn công: Lobsters, r/programming, r/commandline, danh sách iCHAIT/awesome-macOS (luật của họ loại sản phẩm này), plugin marketplace của Anthropic và OpenAI (chỉ nhận plugin), mua sao (bằng chứng cho thấy phản tác dụng và vi phạm chính sách GitHub).

Hai rủi ro phải xử lý trước khi đăng bất cứ đâu:

- **Tên và logo của Claude Code, Codex.** Anthropic cấm dùng tên hoặc logo Claude Code trong tên sản phẩm, logo, hoặc theo cách gợi ý được Anthropic bảo trợ; OpenAI cấm tương tự với logo. Xem [Luật thương hiệu](#luật-thương-hiệu-của-anthropic-và-openai).
- **Văn bản do AI viết.** Hacker News, r/opensource, r/commandline và r/macapps đều phạt hoặc cấm bài viết và bình luận do AI tạo. Bài launch và mọi câu trả lời trong thread phải do owner tự viết.

## Cơ chế phát hiện của GitHub

Nguồn: tài liệu của GitHub. Phần GitHub không ghi lại được đánh dấu "không có tài liệu".

| Cơ chế | GitHub ghi gì | SpaceVibe cần làm gì | Nguồn |
| --- | --- | --- | --- |
| Tìm kiếm repo | "When you omit this qualifier, only the repository name, description, and topics are searched." README chỉ được tìm khi người dùng gõ `in:readme`. | Description và topics phải chứa đúng từ người dùng sẽ gõ: `claude-code`, `codex`, `macos`, `skills`, `hooks`, `subagents`. README hay không cứu được một description trống. | [Searching for repositories](https://docs.github.com/en/search-github/searching-on-github/searching-for-repositories) |
| Xếp hạng tìm kiếm | Mặc định là "best match": "Multiple factors are combined to boost the most relevant item to the top of the result list." Các yếu tố không được liệt kê. Người dùng có thể sắp theo sao, fork, ngày cập nhật. | Không tối ưu được ngoài description và topics. Số sao ảnh hưởng: "Many of GitHub's repository rankings depend on the number of stars a repository has." | [REST search](https://docs.github.com/en/rest/search/search), [Sorting search results](https://docs.github.com/en/search-github/getting-started-with-searching-on-github/sorting-search-results), [Saving repositories with stars](https://docs.github.com/en/get-started/exploring-projects-on-github/saving-repositories-with-stars) |
| Topics | "To help other people find and contribute to your project, you can add topics to your repository". Tối đa 20 topic, mỗi topic 50 ký tự trở xuống, chữ thường, số và gạch nối. | Thêm đủ topic ngay khi mở repo. Trang topic do cộng đồng biên tập nằm ở `github/explore` và từ chối tự quảng bá ("If it is self promotion, it's unlikely to be accepted"), nên không có đường tạo trang topic cho riêng mình. | [Classifying your repository with topics](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/classifying-your-repository-with-topics), [github/explore CONTRIBUTING](https://github.com/github/explore/blob/main/CONTRIBUTING.md) |
| Social preview | PNG, JPG hoặc GIF dưới 1 MB; "we recommend a size of at least 640 by 320 pixels (1280 by 640 pixels for best display)." Không có ảnh thì link chỉ hiện thông tin repo và avatar. | Một ảnh 1280x640 có screenshot thật của app. Mọi link dán vào Reddit, X, Discord đều dùng ảnh này. | [Customizing your repository's social media preview](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/customizing-your-repositorys-social-media-preview) |
| Trending | Không có tài liệu về thuật toán. Bài duy nhất của GitHub là một blog năm 2013: "We look at a variety of data points including stars, forks, commits, follows, and pageviews, weighting them appropriately." và "It's not just about total numbers, but also how recently the events happened." | Không lập kế hoạch dựa trên Trending. Nếu có thì là hệ quả của một đợt sao dồn trong thời gian ngắn. | [Explore what is trending on GitHub](https://github.blog/news-insights/explore-what-is-trending-on-github/) |
| Releases | Link ổn định: "the suffix is `/releases/latest/download/asset-name.zip`". Bản "latest" là bản không phải draft, không phải prerelease. Người dùng có thể watch riêng mục Releases. | Giữ tên asset DMG không đổi giữa các bản để nút tải trên site và README không bao giờ gãy. Quy ước `appcast.xml` của B9 đã theo đúng cơ chế này. | [Linking to releases](https://docs.github.com/en/repositories/releasing-projects-on-github/linking-to-releases), [About releases](https://docs.github.com/en/repositories/releasing-projects-on-github/about-releases) |
| Số lượt tải | Mỗi asset có `download_count` trong Releases API; không có giao diện hiển thị. | Đây là số gần "lượt cài" nhất mà không cần telemetry. Lưu ý Sparkle tải bản cập nhật cũng cộng vào số này nếu feed trỏ về cùng asset. Câu sau là suy luận của người viết, chưa kiểm. | [REST release assets](https://docs.github.com/en/rest/releases/assets) |
| Traffic | Lượt xem, khách duy nhất, clone, trang giới thiệu, trong 14 ngày: "visitors from the past 14 days, referring sites, and popular content". Không có lưu trữ dài hơn. | Xuất dữ liệu qua API mỗi hai tuần trong giai đoạn launch. Đây là công cụ đo miễn phí duy nhất cho biết khách đến từ kênh nào. | [Viewing traffic to a repository](https://docs.github.com/en/repositories/viewing-activity-and-data-for-your-repository/viewing-traffic-to-a-repository), [REST traffic](https://docs.github.com/en/rest/metrics/traffic) |
| Licence | Không có licence: "you retain all rights to your source code and no one may reproduce, distribute, or create derivative works from your work." và "For your repository to truly be open source, you'll need to license it". Licence nhận diện được sẽ hiện ở đầu trang repo và lọc được bằng `license:`. | README hiện ghi "No licence has been chosen yet". Chừng nào còn như vậy thì không được gọi sản phẩm là open source ở bất kỳ kênh nào. | [Licensing a repository](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/licensing-a-repository), [Adding a license](https://docs.github.com/en/communities/setting-up-your-project-for-healthy-contributions/adding-a-license-to-a-repository) |
| Community profile | Insights, Community Standards kiểm README, CODE_OF_CONDUCT, LICENSE, CONTRIBUTING, security policy và issue templates. | Làm đủ danh sách này một lần. GitHub không ghi tác dụng xếp hạng nào của nó; giá trị là tín hiệu tin cậy cho người ghé repo. | [About community profiles](https://docs.github.com/en/communities/setting-up-your-project-for-healthy-contributions/about-community-profiles-for-public-repositories) |
| Discussions | Thông báo, hỏi đáp, bình chọn; có thể mở một discussion cho mỗi release. Không có tác dụng phát hiện nào được ghi. | Bật khi có người dùng hỏi. Trước đó Issues là đủ. | [About discussions](https://docs.github.com/en/discussions/collaborating-with-your-community-using-discussions/about-discussions) |
| Sponsors | Nút Sponsor qua `.github/FUNDING.yml`; GitHub không thu phí với tài trợ từ tài khoản cá nhân. | Không liên quan đến phát hiện. Để sau. | [Displaying a sponsor button](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/displaying-a-sponsor-button-in-your-repository) |
| Chính sách chống gian lận | Cấm "rank abuse, such as automated starring or following" và hoạt động được thưởng bằng "gifts or other give-aways". | Không đổi sao lấy quà, không nhờ nhóm bạn star hàng loạt. | [GitHub Acceptable Use Policies](https://docs.github.com/en/site-policy/acceptable-use-policies/github-acceptable-use-policies) |

GitHub không ghi lại: thuật toán và điều kiện của Trending, các yếu tố của "best match", việc repo mới hay nhỏ có bị loại hoặc trễ trong tìm kiếm không, cách feed Explore chọn repo, và mọi tác dụng xếp hạng của Discussions, Sponsors, community profile, tần suất release hay social preview.

Hướng dẫn của GitHub trong Open Source Guides ([Finding Users for Your Project](https://opensource.guide/finding-users/), [Starting an Open Source Project](https://opensource.guide/starting-a-project/)) là ý kiến, không có số liệu. Những điểm áp được:

- Thông điệp trước kênh: "you should be able to explain what it does, and why it matters."
- Một địa chỉ duy nhất: "Help people find and remember your project by pointing them to a single namespace."
- Đến nơi đối tượng đang có mặt và tham gia trước khi quảng bá: "focus on helping others before asking for things in return."
- Tìm người đang gặp đúng vấn đề: "Answer their question and find a tactful way, when appropriate, to suggest your project as a solution."
- Kiên nhẫn: "Most project launches are an iterative process that can take months or years."
- Danh sách trước launch có dòng "Project has a LICENSE file with an open source license".

## Kênh launch và luật của từng kênh

### Hacker News

Nguồn: [Show HN guidelines](https://news.ycombinator.com/showhn.html), [guidelines](https://news.ycombinator.com/newsguidelines.html), [FAQ](https://news.ycombinator.com/newsfaq.html), [bài mẹo Show HN của moderator](https://news.ycombinator.com/item?id=22336638).

| Luật | Trích | SpaceVibe cần gì |
| --- | --- | --- |
| Phải dùng thử được | "Show HN is for something you've made that other people can play with." "If your work isn't ready for users to try out, please don't do a Show HN." | Chỉ đăng khi DMG public tải được và mở không cần vượt Gatekeeper. README hiện ghi "No public build exists yet", nên hôm nay chưa đủ điều kiện. |
| Không đăng landing page | "Don't post landing pages or fundraisers." | Link trỏ về repo GitHub hoặc trang có nút tải trực tiếp, không trỏ về trang chỉ có giới thiệu. |
| Không rào cản | "Please make it easy for users to try your thing out, ideally without barriers such as signups or emails." | Đã đạt: không tài khoản, không telemetry. Nên nói rõ điều này trong bài. |
| Không xin vote hay bình luận | "Please don't ask friends to upvote or comment. That's not ok on HN." Hậu quả: "We penalize or ban submissions, accounts, and sites that break this rule". | Không gửi link thread cho bạn bè kèm lời nhờ. |
| Không văn bản do AI tạo | "Please don't put generated text in HN posts. Write your text yourself". Moderator: "Write your text by hand. Don't use an LLM to generate any of it (not even a tiny bit". | Owner tự viết tiêu đề, phần mở đầu và mọi câu trả lời. |
| Kể bối cảnh, bỏ giọng quảng cáo | "Include text giving the backstory of how you came to work on this, and explaining what's different about it." "Drop any language that sounds like marketing or sales." | Câu chuyện thật: gom hàng chục skill và hook mà không biết cái nào chạy. |
| Không phải bản nâng cấp nhỏ | "New features and upgrades (\"Foo 1.3.1 is out\") generally aren't substantive enough to be Show HNs." Lặp lại: "once or twice a year". | Dùng lượt Show HN cho bản public đầu tiên dưới tên SpaceVibe, không dùng cho bản vá. |
| Tài khoản | "Please don't use HN primarily for promotion." "Don't have your username be that of your company or project." Tài khoản mới hiện màu xanh. | Dùng tài khoản cá nhân đã có hoạt động thường, không lập tài khoản tên sản phẩm. |

Cách xếp hạng theo FAQ: "The basic algorithm divides points by a power of the time since a story was submitted", cộng với cờ của người dùng, phần mềm chống lạm dụng và thao tác của moderator; karma của người đăng không đẩy bài lên. Moderator có một "second-chance pool" cho bài hay bị trôi ([giải thích](https://news.ycombinator.com/item?id=26998308)). "Launch HN" chỉ dành cho startup của YC ([yli.html](https://news.ycombinator.com/yli.html)).

### Product Hunt

Nguồn: Launch Guide trong [help.producthunt.com](https://help.producthunt.com/en/articles/17734306-1-how-product-hunt-works).

- Ai cũng tự đăng được và miễn phí: "You can, and should, hunt your own product." ([FAQ and myths](https://help.producthunt.com/en/articles/17734646-8-launch-faq-and-myths))
- Form có chỗ cho sản phẩm miễn phí và open source, kèm link repo; repo GitHub là link sản phẩm hợp lệ. ([Build your product page](https://help.producthunt.com/en/articles/17834537-4-build-your-product-page))
- Cấm xin upvote: "Never ask for upvotes." ([How to promote](https://help.producthunt.com/en/articles/17734384-5-how-to-promote-your-launch-and-what-to-avoid))
- Tài khoản mới phải chờ: "you will need to wait one week before you can post a product." ([access to post](https://help.producthunt.com/en/articles/481909-how-can-i-get-access-to-post))
- Được lên trang chủ là quyết định biên tập: "featuring is an editorial decision: meeting them doesn't guarantee a spot." Tiêu chí: Useful, Novel, High Craft, Creative. ([Featuring guidelines](https://help.producthunt.com/en/articles/9883485-product-hunt-featuring-guidelines))
- Giờ: "Every launch goes live at 12:01 AM Pacific Time on its scheduled date". Cuối tuần yên hơn, "which can suit smaller teams and side projects". ([Pick your launch date](https://help.producthunt.com/en/articles/17734355-3-set-your-goals-and-pick-your-launch-date))
- Tài nguyên bắt buộc: tagline tối đa 60 ký tự, mô tả 500, logo 240x240, ít nhất một ảnh 1270x760.
- Launch lại trong vòng hai tháng phải xin phép; đổi giao diện không được tính là cập nhật lớn. ([Relaunch](https://help.producthunt.com/en/articles/17734411-7-relaunch-your-product))

Đánh giá: hợp lệ nhưng đối tượng không trùng khít với người dùng Claude Code và Codex, và không có bằng chứng đo được nào trong nghiên cứu này về tác dụng của Product Hunt lên một công cụ open source. Xếp sau các kênh ở mục kế tiếp.

### Reddit

Luật toàn trang: Reddit định nghĩa spam là "repeated or unsolicited actions (whether automated or manual) that negatively affect users, communities, and/or Reddit itself" và để moderator từng cộng đồng quyết định ([Spam](https://support.reddithelp.com/hc/en-us/articles/360043504051-Spam)). Trang wiki tự quảng bá cũ còn mở nhưng ghi "This page is no longer updated"; quy tắc 10% của nó vẫn được nhiều subreddit dẫn lại ([wiki](https://www.reddit.com/r/reddit.com/wiki/selfpromotion/)).

| Subreddit | Có cho đăng app miễn phí của mình không | Điều kiện đọc được từ sidebar | Nguồn |
| --- | --- | --- | --- |
| r/ClaudeAI | Có, được khuyến khích | Phải "built with Claude/Claude Code or specifically for Claude BY YOU"; "project must be free to try and say so"; "promotional language minimal"; không link giới thiệu; "Posts on the feed now require OP karma>100"; phải gắn flair. | [r/ClaudeAI](https://www.reddit.com/r/ClaudeAI/) |
| r/ClaudeCode | Có, mặc định trong thread hằng tuần | "Simple project sharing belongs in the weekly showcase thread." Bài riêng "must be detailed and explain what you built, how Claude Code was used, and what you learned." | [r/ClaudeCode](https://www.reddit.com/r/ClaudeCode/) |
| r/codex | Có, không có luật cấm | "Posts must be directly related to Codex suite of tools and their users." Bài karma thấp có thể vào hàng chờ, "This does not apply to showcases". Phải đúng flair. | [r/codex](https://www.reddit.com/r/codex/) |
| r/ChatGPTCoding | Chỉ trong thread hằng tuần | Bài quảng bá công cụ hay repo "belong in the weekly Self-Promotion thread." | [r/ChatGPTCoding](https://www.reddit.com/r/ChatGPTCoding/) |
| r/OpenAI | Hạn chế | Tối đa 10% nội dung; "Self-promotional direct link posts to projects are not allowed."; "We want participation first for you to advertise." | [r/OpenAI](https://www.reddit.com/r/OpenAI/) |
| r/opensource | Có, nếu có licence | "Code or repositories linked to MUST have a LICENSE file that MUST be an OSI listed Open Source license". "All AI-generated content is low-effort and ban worthy." Bài đăng rồi bỏ đi có thể bị gỡ. | [r/opensource](https://www.reddit.com/r/opensource/) |
| r/macapps | Có, qua cổng chặt nhất | Feed chính: "200+ Reddit karma, 60+ day old account, pricing flair"; bài phải có bốn nhãn Problem, Comparison, Pricing, Trust; phần Trust qua GitHub đòi "the repo you're promoting is open source and has 100+ stars", dưới ngưỡng thì phải kèm LinkedIn đầy đủ; "One app post per developer per 30 days"; tiêu đề open source thêm tiền tố `[OS]`. Lối phụ: megathread "The App Pile". Danh mục bão hoà gồm "AI chat or wrapper apps" và "Menu bar system and battery monitors"; SpaceVibe có rơi vào đó không là quyền của moderator. | [r/macapps](https://www.reddit.com/r/macapps/), [bài chi tiết của moderator](https://www.reddit.com/r/macapps/comments/1xo5ky1/) |
| r/commandline | Không | "No GUI-only tools or apps"; không nhận phần mềm tương tác với AI tạo sinh trừ dự án đã nổi tiếng. | [r/commandline](https://www.reddit.com/r/commandline/) |
| r/programming | Không cho bài launch | "r/programming is not the place to post a project to get feedback, ask for help, or otherwise promote it." Chỉ nhận bài kỹ thuật sâu; nội dung AI nói chung bị coi là lạc đề. | [r/programming](https://www.reddit.com/r/programming/) |
| r/SideProject | Chưa rõ | Sidebar không hiện luật nào. | [r/SideProject](https://www.reddit.com/r/SideProject/) |

Áp cho SpaceVibe: ba cộng đồng đầu bảng là nơi đúng đối tượng nhất và luật cho phép rõ. Điều kiện chung là tài khoản Reddit của owner đã có karma trên 100 và có lịch sử tham gia. r/macapps nên để sau mốc 100 sao; đăng sớm hơn buộc phải công khai LinkedIn.

### Lobsters và dev.to

- **Lobsters**: chỉ vào được bằng lời mời; "New users (first 70 days) are not allowed to submit self-promo."; tỉ lệ khuyến nghị "self-promo should be less than a quarter of one's stories and comments in the last year." Không dùng được cho launch này. ([about](https://lobste.rs/about))
- **dev.to**: tag `#showdev` là "For showing off projects and launching products." Điều khoản cấm bài "designed primarily for the purposes of promotion or creating backlinks" và bài chỉ dẫn link ra ngoài. Bài có AI hỗ trợ phải khai, và bài do AI viết không được quảng bá sản phẩm kể cả của chính mình. Phù hợp cho một bài kỹ thuật thật (ví dụ cách đếm lượt chạy của skill từ log cục bộ), không phải cho thông báo launch. ([showdev](https://dev.to/t/showdev), [terms](https://dev.to/terms), [AI guidelines](https://dev.to/guidelines-for-ai-assisted-articles-on-dev))

## Kênh phân phối macOS

### Homebrew

Nguồn: [Package Acceptance Policy](https://docs.brew.sh/Package-Acceptance-Policy), [Acceptable Casks](https://docs.brew.sh/Acceptable-Casks), [Cask Cookbook](https://docs.brew.sh/Cask-Cookbook), [Tap Trust](https://docs.brew.sh/Tap-Trust). Các ngưỡng đã kiểm hai lần trên trang gốc.

| Luật | Trích | Ý nghĩa cho SpaceVibe |
| --- | --- | --- |
| Ngưỡng nổi tiếng, người khác nộp | "at least 30 forks, 30 watchers or 75 stars." | Mốc đầu tiên có thể vào official cask, nếu một người dùng không liên quan nộp. |
| Ngưỡng khi tự nộp | "at least 90 forks, 90 watchers or 225 stars for a self-submission by the repository owner" | Owner tự nộp thì cần gấp ba. |
| Tuổi repo | "A code repository less than 30 days old is normally not eligible." | Không tính được trước ngày thứ 30. |
| Nguyên tắc | "A new package must demonstrate public interest beyond its author." và "Homebrew's official repositories are not editorial curation or recommendation services." | Homebrew là kênh cài đặt, không phải kênh phát hiện. Giá trị của nó là giảm ma sát: một lệnh thay cho tải và kéo thả. |
| Gatekeeper | Cask macOS "must not require System Integrity Protection or Gatekeeper to be disabled or bypassed." | DMG ký Developer ID, notarize và staple theo B9 đã đạt. |
| Tự cập nhật | `auto_updates true` dành cho app có "Check for Updates…"; cask mới phải có `livecheck` chạy được; có chiến lược `:sparkle` đọc thẳng appcast. | Sparkle không cản trở. Appcast hiện có là nguồn cho livecheck. |
| Kiến trúc | "A cask must work on every operating system and architecture it declares." Khai `depends_on arch: :arm64` là hợp lệ. | Bản build theo kiến trúc máy chủ (arm64) được chấp nhận nếu khai đúng. |
| Tap riêng | "Software that does not meet the official criteria can generally be maintained in a third-party tap." Tên repo nên bắt đầu bằng `homebrew-`; file đặt trong thư mục `Casks`. | Làm được ngay hôm nay. |
| Tin cậy tap | "Non-official taps require explicit trust by default since Homebrew 6.0.0." "Installing a fully qualified formula or cask name trusts only that item". | README phải ghi lệnh đầy đủ `brew install --cask <user>/<tap>/<cask>`; lệnh ngắn sau `brew tap` sẽ vướng bước trust. |
| Quy định về AI khi nộp PR | "You must disclose in the initial issue or pull request that you used AI/LLM"; "You must answer all maintainer questions and pull request review comments yourself, without using AI/LLM." | Khi nộp official cask, owner tự trả lời review. ([CONTRIBUTING](https://github.com/Homebrew/homebrew-cask/blob/HEAD/CONTRIBUTING.md)) |
| Đo lường | Analytics công khai theo cask cho 30, 90 và 365 ngày; "install events include upgrades and reinstalls, so these counts measure operations rather than unique users." Cask của tap bên thứ ba có xuất hiện trong dữ liệu JSON. | Một nguồn đo thứ hai bên cạnh `download_count`. ([Analytics](https://docs.brew.sh/Analytics)) |

Quan sát, không phải luật: trong sáu công cụ cùng ngách đã xem, mọi app macOS đều phát hành DMG trên GitHub Releases và phần lớn có thêm Homebrew cask (bảng ở mục [Công cụ cùng ngách](#công-cụ-cùng-ngách-quan-sát)).

### Mac App Store và lần mở đầu tiên

- **Mac App Store không khả thi**: "To distribute a macOS app through the Mac App Store, you must enable the App Sandbox capability." App đọc và ghi `~/.claude`, `~/.codex`, liệt kê tiến trình và gửi SIGTERM, những việc sandbox không cho. ([App Sandbox](https://developer.apple.com/documentation/security/app-sandbox))
- **Lần mở đầu tiên của bản notarize**: Gatekeeper vẫn hỏi một lần, "Gatekeeper also requests user approval before opening downloaded software for the first time" ([Apple Platform Security](https://support.apple.com/guide/security/gatekeeper-and-runtime-protection-sec5599b66df/web)). Staple cho phép lần mở đầu chạy cả khi offline ([Notarizing macOS software](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)). Câu chữ chính xác của hộp thoại không có trong hai trang đã đọc.

### Danh sách và thư mục cho app macOS

| Nơi | Sao (2026-11-21) | Điều kiện | Hợp với SpaceVibe | Nguồn |
| --- | --- | --- | --- | --- |
| serhii-londar/open-source-mac-os-apps | 51.475 | Chỉ open source; sửa `applications.json`, không sửa README; "Lacks license" là lý do bị xoá; README tiếng Anh rõ ràng; có commit trong 2 năm. Không có ngưỡng sao hay tuổi. | Có, sau khi có licence | [CONTRIBUTING](https://github.com/serhii-londar/open-source-mac-os-apps/blob/master/CONTRIBUTING.md) |
| jaywcjlove/awesome-mac | 118.990 | Không đòi open source, không ngưỡng sao; một PR một app; xếp theo bảng chữ cái; phải đồng bộ bốn bản README (EN, ZH, JA, KO). | Có | [CONTRIBUTING](https://github.com/jaywcjlove/awesome-mac/blob/master/docs/CONTRIBUTING.md) |
| jaywcjlove/awesome-swift-macos-apps | 1.819 | App macOS open source viết bằng Swift; nhận PR; không có ngưỡng. | Có | [README](https://github.com/jaywcjlove/awesome-swift-macos-apps) |
| iCHAIT/awesome-macOS | 19.522 | Loại trừ rõ: "No AI prompt wrappers or software whose main purpose is interfacing with generative tools like LLMs, chatbots, code generation APIs and similar, including agents." | Không. SpaceVibe quản lý cấu hình của coding agent, rất dễ bị xếp vào nhóm này. | [contributing](https://github.com/iCHAIT/awesome-macOS/blob/master/.github/contributing.md) |
| AlternativeTo | | Miễn phí, cần tài khoản đã xác thực email; "Submitted apps go into a review backlog, which is usually months long."; có phí tuỳ chọn để lên đầu hàng chờ, không bảo đảm được duyệt. | Nộp một lần rồi quên | [FAQ](https://alternativeto.net/faq), [terms](https://alternativeto.net/terms/) |
| MacUpdate | | Form nhận tên, link tải trực tiếp, mô tả, yêu cầu hệ thống. Trang luật duyệt trả 404. | Chưa đủ thông tin | [submit](https://www.macupdate.com/help/submit-app) |
| Setapp | | Chợ thuê bao trả phí có tuyển chọn. | Không | [developers](https://setapp.com/developers) |

## Kênh riêng của hệ Claude Code và Codex

### Bề mặt chính thức

| Bề mặt | App desktop độc lập có vào được không | Luật | Nguồn |
| --- | --- | --- | --- |
| Plugin marketplace của Claude Code | Không | Marketplace chỉ liệt kê plugin (skills, agents, hooks, MCP servers). Marketplace chính thức không nhận nộp qua cổng, và repo ghi "Do not open a pull request here: pull requests are not monitored". | [plugin marketplaces](https://code.claude.com/docs/en/plugin-marketplaces), [claude-plugins-official](https://github.com/anthropics/claude-plugins-official) |
| Directory của Anthropic | Không | "A directory listing is either a plugin bundle or an MCP connector." | [publish](https://claude.com/docs/directory/publish) |
| Repo `anthropics/claude-code` | Không | Discussions tắt, issue trống bị khoá, README không có mục công cụ cộng đồng; chỉ dẫn sang Discord. | [repo](https://github.com/anthropics/claude-code) |
| Discord "Claude Developers" | Có thể | README của repo mô tả là nơi "discuss your projects with the community". Luật chia sẻ dự án nằm sau bước tham gia server, chưa đọc được. | [repo](https://github.com/anthropics/claude-code) |
| Form "Submit your build" của Anthropic | Có | "Share projects you've built with Claude to be considered for a feature on Claude's social channels or marketing." Không bảo đảm được chọn; quyền sử dụng đã cấp thì không rút lại được. | [community](https://claude.com/community), [điều khoản](https://support.claude.com/en/articles/15485501-submit-your-build-how-it-works-and-what-you-re-agreeing-to) |
| Discussions của `openai/codex`, mục "Show and tell" | Có | Mục có mô tả "Show off something you've made" và đang có bài của công cụ bên thứ ba (bài ngày 2026-11-19). Không tìm thấy luật tự quảng bá riêng. Repo không nhận PR từ ngoài. | [repo](https://github.com/openai/codex), [contributing](https://github.com/openai/codex/blob/main/docs/contributing.md) |
| Diễn đàn OpenAI Developer Community | Có, giới hạn | "Share the cool things you have built, but avoid repetitive or overly promotional posts." Có danh mục Codex với mục con Codex CLI; không đăng chéo cùng nội dung ở nhiều danh mục. | [FAQ](https://community.openai.com/faq) |
| Plugin catalog của Codex | Không | Chỉ nhận plugin. | [plugins](https://learn.chatgpt.com/docs/plugins) |

Một cửa phụ: một plugin đi kèm (ví dụ một skill mở SpaceVibe) có thể vào directory, nhưng đó là một sản phẩm khác với app và nằm ngoài phạm vi ghi chú này.

### Luật thương hiệu của Anthropic và OpenAI

- **Anthropic** (đã kiểm hai lần trên trang gốc): "you can't use the Claude Code or Anthropic names or logos as part of your own product, feature, or company name, in your own logo, or in a way that suggests Anthropic built, endorses, or is partnered with your product. Any other use of Anthropic's names or logos is governed by our Trademark Guidelines and requires our written permission." Câu cho phép viết chữ thường nằm trong ngữ cảnh sản phẩm cài sẵn hoặc chạy Claude Code. ([Legal and compliance](https://code.claude.com/docs/en/legal-and-compliance), [Trademark Guidelines](https://www.anthropic.com/legal/trademark-guidelines))
- **OpenAI**: "We do not permit model names in app titles because there is concern that it confuses end users." Với logo, cấm "Incorporate the logo into your own branding" và "Misrepresent your relationship with OpenAI, imply endorsement". Trang không có câu nào gọi tên "Codex". ([Brand guidelines](https://openai.com/brand/))
- **Áp cho SpaceVibe** (diễn giải của người viết, không phải tư vấn pháp lý): tên "SpaceVibe" không chứa nhãn hiệu nào nên an toàn. Mô tả bằng chữ kiểu "for Claude Code and Codex" là cách các công cụ cùng ngách đang làm, thường kèm một dòng không liên kết (một công cụ GUI cùng ngách ghi "not affiliated with, endorsed by, or sponsored by Anthropic"). Điểm cần owner xem: app và landing có hiển thị logo của hai CLI (widget phiên hiện "CLI logo" cho mỗi phiên), và việc dùng logo là phần luật nói cần cho phép bằng văn bản.
- **Liên quan trang Limits**: "developers may not collect, store, or intermediate Claude.ai credentials or session tokens". SpaceVibe đọc snapshot status line và log cục bộ, không đọc credential (S-R3), nên không chạm luật này; nên nói rõ điều đó trong README vì người dùng trong ngách này hay hỏi.

### Danh sách awesome

| Danh sách | Sao | Luật nộp | Hợp với SpaceVibe | Nguồn |
| --- | --- | --- | --- | --- |
| hesreallyhim/awesome-claude-code | 58.470 | Repo phải "Be at least 14 days old (14 days since first commit on default branch) AND show signs of active development" hoặc "Have at least 100 stars." Chỉ nộp qua form issue trên web: "Do not open a PR. Just fill out the form."; "resource recommendations must be created by human beings"; mỗi lần một mục; mô tả không phải lời chào hàng. Form có ô xác nhận tài nguyên dành riêng cho Claude Code; một app đa nhà cung cấp đã có trong danh sách. | Có. Mục phù hợp: Usage & Cost, Configuration. Owner phải tự điền form. | [CONTRIBUTING](https://github.com/hesreallyhim/awesome-claude-code/blob/main/CONTRIBUTING.md) |
| RoggeOhta/awesome-codex-cli | 582 | Issue hoặc PR sửa README; phải liên quan trực tiếp tới Codex CLI; không nhận "Self-promotion without substance — your project needs real users or a clear unique value." | Có, có mục GUI & Desktop Apps và Skills Management | [CONTRIBUTING](https://github.com/RoggeOhta/awesome-codex-cli/blob/main/CONTRIBUTING.md) |
| VoltAgent/awesome-claude-code-subagents, VoltAgent/awesome-agent-skills, composio-community/awesome-codex-skills, hashgraph-online/awesome-codex-plugins | 1.596 đến 37.393 | Chỉ nhận subagent, skill hoặc plugin. | Không | README của từng repo |
| sindresorhus/awesome | 540.097 | Luật 30 ngày chỉ áp cho việc thêm cả một danh sách, không áp cho từng mục. | Không liên quan | [pull_request_template](https://github.com/sindresorhus/awesome/blob/main/pull_request_template.md) |

Lời của chính người giữ awesome-claude-code, đáng đọc nguyên văn: chuỗi sự kiện có khả năng xảy ra là "(i) Build something awesome; (ii) Get users; (iii) Submit it to Awesome Claude Code", và "If \"getting on the list\" is any part of a promotional strategy for your project, you should be prepared to have a backup plan." Danh sách là hệ quả của việc có người dùng, không phải nguồn tạo ra người dùng đầu tiên.

### Newsletter có đường nộp được ghi rõ

- **Console.dev**: nhận đề cử qua email, tiêu chí là các câu hỏi như "Is the primary user a developer?" và "Is it being actively maintained with regular bug fixes and updates?"; "We do not do sponsored reviews." ([selection criteria](https://console.dev/selection-criteria))
- **Changelog News**: "The golden rule: if your fellow devs will find it interesting, submit it." Cần đăng nhập để nộp. ([submit](https://changelog.com/news/submit))
- **TLDR, Hacker Newsletter**: không có đường nộp biên tập; Hacker Newsletter chọn từ Hacker News. ([tldr.tech](https://tldr.tech/), [hackernewsletter.com](https://hackernewsletter.com/))

### Công cụ cùng ngách (quan sát)

Quan sát ngày 2026-11-21 từ README và GitHub API, không phải luật. "Có trong" chỉ kiểm bốn danh sách: awesome-claude-code, awesome-codex-cli, awesome-mac, open-source-mac-os-apps.

| Công cụ | Sao | Cách cài theo README | Có trong |
| --- | --- | --- | --- |
| `farion1231/cc-switch` (GUI cấu hình, đa nền tảng) | 156.059 | `brew install --cask cc-switch` (khuyến nghị) hoặc DMG | awesome-codex-cli, awesome-mac, open-source-mac-os-apps |
| `steipete/CodexBar` (menu bar usage, macOS) | 23.250 | GitHub Releases hoặc Homebrew cask; Sparkle | awesome-codex-cli, awesome-mac |
| `winfunc/opcode` (GUI cho Claude Code) | 22.453 | Build từ source | không có trong bốn danh sách |
| `ccusage/ccusage` (CLI báo cáo usage) | 19.529 | `npx ccusage@latest` | awesome-claude-code, awesome-codex-cli |
| `Shpigford/chops` (quản lý skill, macOS, gần SpaceVibe nhất) | 2.118 | DMG trực tiếp; Sparkle; không có official cask | awesome-codex-cli |
| `tddworks/ClaudeBar` (menu bar quota, macOS) | 1.586 | Homebrew cask hoặc DMG đã notarize | awesome-claude-code |

Điều rút ra được: ngách này đã có người chơi lớn ở phần usage và chuyển cấu hình. Phần SpaceVibe có mà bảng này chưa thấy ai nêu trong README là nối kho skill, subagent, hook với số lần thực chạy từ log. Đây là nhận định của người viết từ sáu README, chưa phải khảo sát đầy đủ thị trường.

## Bằng chứng: cái gì thật sự kéo người dùng

Gần như mọi bằng chứng đo được đều lấy số sao GitHub làm thước đo và mang tính tương quan. Không có nghiên cứu nào đo lượt cài của một app macOS.

### A. Nghiên cứu có dữ liệu

| Nghiên cứu | Mẫu | Kết quả chính | Giới hạn |
| --- | --- | --- | --- |
| Borges, Hora, Valente, ICSME 2016 ([arXiv 1606.04984](https://arxiv.org/abs/1606.04984)) | 2.500 repo nhiều sao nhất | "half of the repositories gain at least 53% more stars in the week following major releases"; nhưng "75% of the systems gain at most 4.3% of their stars in the week following major releases". Kiểu tăng trưởng: chậm 65,7%, vừa 26,9%, nhanh 5,7%, lan truyền 1,6%. | Tương quan; chỉ repo đã nổi tiếng; dữ liệu 2016. |
| Borges và Valente, JSS 2018 ([arXiv 1811.07643](https://arxiv.org/abs/1811.07643)) | Khảo sát 791 developer | "three out of four developers consider the number of stars before using or contributing". Trong nhóm repo tăng kiểu lan truyền, 16 trên 22 developer gắn nó với bài thành công trên mạng xã hội, "mostly Hacker News". | Tự khai; mẫu 22 người rất nhỏ. |
| Borges và Valente, IEEE Computer 2019 ([arXiv 1908.04219](https://arxiv.org/abs/1908.04219)) | 100 repo hàng đầu so với 100 repo ngẫu nhiên; 3.019 bài Hacker News | "most Hacker News posts do not attract attention" (trung vị 3 upvote). Với bài thành công: trung vị 74 sao trong ba ngày trước, 138 sao trong ba ngày sau. 32 trong 100 repo hàng đầu không dùng kênh quảng bá nào. | So trước và sau trên repo đã có hơn 23.000 sao; không có nhóm đối chứng. |
| Fang và cộng sự, ICSE 2022 ([PDF](https://cmustrudel.github.io/papers/fang2022twitter.pdf)) | 44.544 tweet, 2.370 repo, difference-in-differences | "around 7% increase in stars on average for every set of tweets mentioning a repository", tức khoảng hơn một sao mỗi đợt. "tweet bursts from project contributors can be expected to attract 38% fewer new stars". | Thiết kế nhân quả tốt nhất trong danh sách; hiệu ứng tuyệt đối rất nhỏ; Twitter năm 2019. |
| Kraishan, arXiv 2025, chưa bình duyệt ([arXiv 2511.04453](https://arxiv.org/html/2511.04453v1)) | 138 repo AI được đăng lên Hacker News, 2024 đến 2025 | Trung bình 121 sao sau 24 giờ, 289 sau một tuần; trung vị "run much lower". "The Show HN tag provides no advantage after accounting for project maturity." | Chỉ gồm repo đã được đăng và được chú ý, trong thời AI đang nóng; tác giả nói rõ không kết luận nhân quả. |
| arXiv 2506.12643, 2025 ([HTML](https://arxiv.org/html/2506.12643v1)) | 2.195 bài Hacker News về dự án AI | Sao, fork và contributor tăng có ý nghĩa thống kê trong tháng sau bài đăng (sao p = 0,001). | Không có độ lớn hiệu ứng, không có nhóm đối chứng. |
| He và cộng sự, ICSE 2026 ([arXiv 2412.13459](https://arxiv.org/abs/2412.13459)) | 6 triệu sao nghi giả trên 26.254 repo | Hiệu ứng ngắn hạn của sao mua "is about 5x smaller than that of real stars", sau hai tháng chuyển âm. Khuyến nghị: "recommend against buying fake stars for growth hacking". | Hồi quy quan sát. |
| Liu, Noei, Lyons, IST 2022 ([PDF](https://enoei.github.io/papers/liu2022readme.pdf)) | 14.901 repo Java | README có tên dự án, cách dùng, cách cài, licence, đoạn code hoặc ảnh "tend to get more stars". | Tương quan; chỉ Java. |
| Wang, Wang, Chen, JSS 2023 ([PDF](https://petertsehsun.github.io/papers/jss_2023_readme.pdf)) | 5.000 repo | Sau khi kiểm soát biến, "the number of lists and the frequency of updates are the most significantly important factors". | Tác giả nói rõ không tìm nhân quả; dễ là nhân quả ngược. |
| Trockman và cộng sự, ICSE 2018 ([PDF](https://www.cs.cmu.edu/~ckaestne/pdf/icse18badges.pdf)) | 294.941 package npm | Lượt tải tăng trung bình 33% quanh thời điểm thêm badge, không duy trì; quá 5 badge thì tương quan âm. | Thư viện npm, không phải app; không khẳng định nhân quả. |
| GitHub Open Source Survey 2017 ([trang kết quả](https://opensourcesurvey.org/2017/)) | 5.500 người | Tài liệu thiếu hoặc lỗi thời "observed by 93% of respondents"; "64% say an open source license is very important in deciding whether to use a project". | Khảo sát năm 2017. |

Chưa tìm thấy nghiên cứu nào tách riêng tác dụng của GIF hay video demo trong README, hay đo quan hệ giữa nhịp release và lượt dùng.

### B. Post-mortem do chính người bảo trì viết

Không tìm được post-mortem nào của một app macOS open source miễn phí có số liệu theo từng kênh. Các trường hợp dưới đây là công cụ developer lân cận, giá trị ở mức giai thoại.

| Dự án | Số liệu tác giả đưa | Tác giả rút ra | Độ gần với SpaceVibe |
| --- | --- | --- | --- |
| [BookStack](https://www.bookstackapp.com/blog/9000-stars-and-the-effects-of-hacker-news/) (2022) | Show HN lên đầu: 13.000 khách trong ngày so với khoảng 700 thường lệ; 736 sao trong tháng so với kỷ lục cũ 244; lưu lượng giữ mức tăng trung bình khoảng 36% hai tháng sau. | Đỉnh tan sau khoảng ba ngày; sao "mostly a vanity metric". | Web app đã có hàng nghìn sao, không phải lần launch đầu. |
| [Trooper](https://dev.to/shouvik12/i-tracked-every-github-traffic-spike-for-my-open-source-llm-proxy-for-7-weeks-then-i-did-the-exact-39ln) | Launch trên bốn subreddit: khoảng 7.000 lượt xem; ngày cao nhất 375 clone. LinkedIn: thêm 34 clone. | "Precision beats reach"; đăng lại cùng subreddit khi có tính năng mới vẫn hiệu quả. | Một người, đối tượng dùng AI, CLI. Gần nhất về đối tượng. |
| [agmsg](https://dev.to/fujibee/lessons-from-open-sourcing-a-cli-agent-messaging-layer-320-stars-in-a-week-1b75) | Từ 5 lên 320 sao trong một tuần. Bài đầu: khoảng 3.600 lượt hiển thị, gần như không chuyển đổi. | Video demo 23 giây dẫn đầu; bình luận của tác giả trên HN bị bộ lọc spam ẩn; Reddit chặn tài khoản mới theo tuổi và karma. | Một người, công cụ cho AI coding CLI. |
| [fast-copy](https://dev.to/krit83/i-launched-an-open-source-cli-tool-with-zero-audience-heres-what-happened-in-10-days-1d6g) | 10 ngày: 557 clone, 100 khách duy nhất. Show HN: "It got 2 points and zero comments", 14 khách. Reddit: 6 khách sau khi bị bộ lọc spam gỡ. | Binary dựng sẵn tạo khác biệt thấy được. | Một người, không có sẵn khán giả. Mức sàn thực tế. |
| [Batty](https://dev.to/battyterm/building-in-public-our-open-source-growth-dashboard-after-4-weeks-55hd) | 4 tuần: từ 1 lên 13 sao sau 15 bài viết. | Reddit gần như bằng không; Show HN bị chặn vì tài khoản bị gắn cờ. | Công cụ cho AI agent. Cho thấy nhiều nội dung vẫn có thể không ra gì. |
| [Lazygit](https://jesseduffield.com/Lazygit-5-Years-On/) (2023) | 37.000 sao, 359.000 lượt tải trực tiếp, Homebrew 15.000 lượt cài theo yêu cầu trong một năm. | Lần ra mắt trên HN được đẩy bởi tranh luận trong bình luận; tài liệu nằm trong repo. | Một người lúc launch; nhìn lại 5 năm, không phải số ngày launch. |
| [Mutify](https://dev.to/alex_barashkov/the-challenges-of-building-own-macos-app-1acd) (2019) | "We got 159 stars on Github, more than 8000 installations, and zero contributors." | Không có số theo kênh. | App tiện ích macOS. Cho thấy với app Mac, lượt cài có thể vượt xa số sao. |

Ba điều các trường hợp này cùng ủng hộ, ở mức giai thoại:

1. Lên trang đầu Hacker News cho một đỉnh một đến ba ngày và một phần dư kéo dài (BookStack).
2. Tài khoản mới không có khán giả thường nhận gần như không gì từ Show HN và bị bộ lọc spam của Reddit lẫn HN chặn (fast-copy, agmsg, Batty).
3. Cộng đồng nhỏ đúng đối tượng thắng kênh rộng (Trooper).

### C. README và lần chạy đầu như một phễu

- GitHub: "A README is often the first item a visitor will see when visiting your repository." Nội dung nên có: dự án làm gì, vì sao hữu ích, bắt đầu thế nào, hỏi ở đâu, ai bảo trì. ([About READMEs](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/about-readmes))
- Bằng chứng tương quan ở mục A: README có cách cài, cách dùng, licence và ảnh đi cùng số sao cao hơn; quá nhiều badge thì không.
- Các bước của phễu SpaceVibe từ tài liệu đã đọc: trang repo (description, ảnh, licence hiện ở đầu trang) → README (một câu nói app làm gì, một screenshot, một nút tải) → `releases/latest/download/<asset>` → một hộp thoại Gatekeeper → màn hình đầu tiên. Bước nào hiện cũng chưa tồn tại công khai: chưa có bản build public, chưa có licence, README chưa có screenshot hay link tải.
- Hệ quả đo được: vì số sao là thước đo người khác dùng để quyết định ("three out of four developers consider the number of stars") và là cổng của Homebrew, r/macapps và awesome-claude-code, một lời nhắc star đặt đúng chỗ là hợp lý. Tác giả Lazygit ghi nhận lời nhắc trong app; với SpaceVibe đây là thay đổi UI, thuộc quyền owner và chính sách in-product ở mục 5.4 của chiến lược workspace.

## Đã quyết trong workspace và nghiên cứu này khớp thế nào

| Đã quyết | Ở đâu | Nghiên cứu này bổ sung hoặc va chạm gì |
| --- | --- | --- |
| Một campaign tại một thời điểm, thứ tự Deck rồi Bench; Board và Active đứng ngoài hàng đợi | [Chiến lược marketing workspace](../../../docs/specs/2026-08-27-spacevibe-marketing-strategy-design.md) M1, mục 3 | **Va chạm cần owner xử lý**: chiến lược viết ngày 2026-08-27, trước khi app này tồn tại, nên SpaceVibe (app) không có trong hàng đợi. Launch app này cần một slot campaign hoặc một spec mốc mới. |
| Tối đa hai acquisition motion đang được nuôi | M2 | Khớp với bằng chứng "precision beats reach". Hai motion có cơ sở nhất: cộng đồng Reddit của Claude Code và Codex, và một lần Show HN. Danh sách awesome và Homebrew là việc làm một lần, không phải motion cần nuôi. |
| Cổng sẵn sàng: promise, proof thật, một CTA, đường đo | M3 | Trùng với luật Show HN (phải dùng thử được) và Product Hunt (không nhận sản phẩm chỉ có form đăng ký). Proof là screenshot từ fixture tổng hợp (S-R2), không từ cấu hình thật. |
| Nội dung phải có nguồn thật, không bịa adoption | M6 | Trùng chính sách GitHub về hoạt động giả và nghiên cứu về sao giả. |
| Outcome quyết định, diagnostic giải thích | M7 | Sao, lượt xem và `download_count` là diagnostic. Outcome kiểu Deck (cài và mở thật, quay lại sau 7 ngày) không đo được bằng công cụ sẵn có vì app không có telemetry (S-R5); phải thu thủ công qua phản hồi. |
| Paid ads, influencer, PR, chương trình SEO lớn nằm ngoài phạm vi | Mục 9 | Nghiên cứu không đề xuất kênh nào trong số đó. Phí ưu tiên của AlternativeTo và openalternative cũng thuộc nhóm trả tiền. |
| Tải về và feed cập nhật trên GitHub Releases; repo phải public dưới đúng tên | AGENTS.md B9, go-core plan D-1 (`mxrsv/spacevibe`, public từ 2026-11-21) | Khớp cơ chế `releases/latest/download/<asset>` của GitHub. Đồng hồ 30 ngày của Homebrew và 14 ngày của awesome-claude-code tính theo tuổi repo và commit đầu trên nhánh mặc định. Việc đổi tên repo có đặt lại mốc nào không thì chưa kiểm. |
| `spacevibe.dev` là landing của app; `/` hiện tại không được deploy | SV10, [landing spec, Deploy gates](../specs/2026-11-05-spacevibe-landing.md#deploy-gates) | Open Source Guides khuyên có website, nhưng không kênh nào ở trên bắt buộc: repo GitHub là link hợp lệ cho Show HN, Product Hunt và mọi subreddit đã đọc. Landing không chặn launch. |
| Chưa chọn licence | README, go-core plan (mục L8 chưa có chỗ) | Đây là điểm chặn số một của nghiên cứu này. |
| Không telemetry, không request nào ngoài cập nhật | S-R5, PRODUCT.md | Là điểm bán với đối tượng này và thoả luật "không rào cản" của Show HN. Cái giá: mọi con số adoption phải lấy từ GitHub và Homebrew. |
| Bản `v0.1.0` (tên cũ) đã deprecated, không cập nhật lên SpaceVibe | SV11, SV14 | Bản public đầu dưới tên SpaceVibe là thứ đủ lớn để làm Show HN theo luật "major overhaul". |

## Câu hỏi chỉ owner trả lời được

1. **Licence nào?** Cần một licence OSI. Open Source Guides ghi "It's hard to go wrong with the MIT License if you're starting with a blank slate" ([legal](https://opensource.guide/legal/)); lựa chọn còn phụ thuộc owner có muốn chặn bản fork đóng hay không.
2. **SpaceVibe (app) có được một slot campaign không, và khi nào?** Chiến lược workspace hiện xếp Deck rồi Bench. Cần quyết ở cấp workspace (M1).
3. **Logo của Claude Code và Codex trong app và landing**: giữ, thay bằng chữ, hay xin phép? Luật ở mục thương hiệu; đây là rủi ro pháp lý, không phải gu.
4. **Tài khoản nào đứng tên launch?** Cần biết tài khoản Reddit, Hacker News và Product Hunt của owner hiện có karma, tuổi và lịch sử thế nào so với các ngưỡng ở trên. Nếu chưa đủ thì phải bắt đầu tham gia từ bây giờ.
5. **Owner có sẵn lòng tự viết tay bài launch và trả lời bình luận bằng tiếng Anh không?** Nhiều kênh cấm văn bản do AI tạo; đây là chi phí thời gian thật trong ngân sách 5 đến 8 giờ mỗi tuần.
6. **Có công khai danh tính thật không?** r/macapps đòi LinkedIn đầy đủ khi repo dưới 100 sao.
7. **Thước đo thành công của vòng đầu là gì?** Ví dụ theo mẫu pilot của Deck: số người cài và mở, số người quay lại sau 7 ngày. Không có telemetry nên cần chọn cách thu.
8. **Có tạo Homebrew tap riêng không?** Đó là một repo mới trên tài khoản của owner, thuộc ngã ba "thêm repo" của workspace.
9. **Có lời nhắc star trong app hoặc README không?** Chạm vào chính sách in-product (mục 5.4) và giao diện.

## Chưa kiểm chứng

- Câu chữ chính xác của các trích dẫn đọc qua công cụ tóm tắt trang (Apple support, AlternativeTo, MacUpdate, Setapp, openalternative, claude.com, openai.com/brand, community.openai.com, và các bài báo đọc qua bản HTML: Kraishan 2025, arXiv 2506.12643, Open Source Survey 2017).
- Trong các nghiên cứu: phần trăm lý do star ở Borges 2018 (bảng 2), trung vị sao theo loại chủ sở hữu ở Borges 2016, và Cliff's delta ở Borges 2019 được đọc từ bản HTML, chưa đối chiếu PDF.
- Luật subreddit nằm ngoài sidebar: danh sách flair, ngưỡng automod, wiki. Luật của r/SideProject chưa đọc được.
- Luật chia sẻ dự án trong Discord của Anthropic.
- MacUpdate từ chối app thiếu bản tiếng Anh và duyệt tay mọi bài nộp: chỉ thấy trong đoạn trích kết quả tìm kiếm.
- openalternative.co đòi dự án open source, đang bảo trì và là lựa chọn thay thế cho một sản phẩm đóng: chỉ thấy ở nguồn bên thứ ba.
- Cask của tap bên thứ ba có trang riêng trên formulae.brew.sh hay không; mới chỉ thấy chúng trong dữ liệu analytics JSON.
- BitBar tăng từ khoảng 85 lên hơn 4.800 sao trong tuần sau khi lên trang đầu Hacker News: chỉ thấy trong đoạn trích tìm kiếm, bài gốc không tải được.
- Việc đổi tên repo ngày 2026-11-21 có ảnh hưởng tới cách Homebrew và awesome-claude-code tính tuổi repo hay không.
- `download_count` có gộp lượt tải của Sparkle hay không, với cách đặt feed hiện tại.
- Nhận định SpaceVibe là công cụ duy nhất nối kho với số lần thực chạy: dựa trên sáu README, chưa khảo sát đủ.

## Nguồn không tải được

- `https://www.reddit.com/r/<tên>/about/rules.json` của mọi subreddit: 403. `old.reddit.com/r/<tên>/about/rules`: tường đăng nhập.
- Wiki chính sách AI của r/programming, bài "Get Post Approval" của r/macapps, thread showcase hằng tuần của r/ClaudeCode: chưa mở hoặc không trích được nội dung.
- `https://www.producthunt.com/launch`: Cloudflare 403; dùng Launch Guide ở help centre thay thế.
- Bài "how to launch on HN" trên ycombinator.com: 404 ở hai URL đã thử.
- `https://macupdate.freshdesk.com/support/solutions/articles/5000548248-listing-guidelines`: 404.
- `https://docs.setapp.com/docs/introduction`: 404.
- `https://openalternative.co/submit`: form nằm sau đăng nhập.
- PDF đầy đủ Trademark Guidelines của Anthropic; các mục con "Language" trong trang brand của OpenAI.
- `developers.openai.com/plugins/deploy/submission`, `claude.com/community/ambassadors`, trang `/guidelines` của diễn đàn OpenAI.
- Bài của tác giả BitBar trên Medium về lần lên đầu Hacker News: kết nối bị ngắt hai lần.
- Hai bài trên Indie Hackers về launch app Mac native: 403 hoặc chưa mở.
- Qiu và cộng sự, "The Signals that Potential Contributors Look for When Choosing Open-source Projects": tải được PDF nhưng chưa đọc.
- Các discussion cộng đồng của GitHub về Trending (#163970, #3083, #57196): chưa mở.

## Danh sách nguồn

GitHub
- https://docs.github.com/en/search-github/searching-on-github/searching-for-repositories
- https://docs.github.com/en/search-github/getting-started-with-searching-on-github/sorting-search-results
- https://docs.github.com/en/rest/search/search
- https://docs.github.com/en/get-started/exploring-projects-on-github/saving-repositories-with-stars
- https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/classifying-your-repository-with-topics
- https://github.com/github/explore/blob/main/CONTRIBUTING.md
- https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/customizing-your-repositorys-social-media-preview
- https://github.blog/news-insights/explore-what-is-trending-on-github/
- https://docs.github.com/en/repositories/releasing-projects-on-github/about-releases
- https://docs.github.com/en/repositories/releasing-projects-on-github/linking-to-releases
- https://docs.github.com/en/rest/releases/assets
- https://docs.github.com/en/repositories/viewing-activity-and-data-for-your-repository/viewing-traffic-to-a-repository
- https://docs.github.com/en/rest/metrics/traffic
- https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/licensing-a-repository
- https://docs.github.com/en/communities/setting-up-your-project-for-healthy-contributions/adding-a-license-to-a-repository
- https://docs.github.com/en/communities/setting-up-your-project-for-healthy-contributions/about-community-profiles-for-public-repositories
- https://docs.github.com/en/discussions/collaborating-with-your-community-using-discussions/about-discussions
- https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/displaying-a-sponsor-button-in-your-repository
- https://docs.github.com/en/site-policy/acceptable-use-policies/github-acceptable-use-policies
- https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/about-readmes
- https://opensource.guide/finding-users/
- https://opensource.guide/starting-a-project/
- https://opensource.guide/legal/
- https://opensourcesurvey.org/2017/

Kênh launch
- https://news.ycombinator.com/showhn.html
- https://news.ycombinator.com/newsguidelines.html
- https://news.ycombinator.com/newsfaq.html
- https://news.ycombinator.com/item?id=22336638
- https://news.ycombinator.com/item?id=26998308
- https://news.ycombinator.com/yli.html
- https://help.producthunt.com/en/articles/17734306-1-how-product-hunt-works
- https://help.producthunt.com/en/articles/17734355-3-set-your-goals-and-pick-your-launch-date
- https://help.producthunt.com/en/articles/17834537-4-build-your-product-page
- https://help.producthunt.com/en/articles/17734384-5-how-to-promote-your-launch-and-what-to-avoid
- https://help.producthunt.com/en/articles/17734411-7-relaunch-your-product
- https://help.producthunt.com/en/articles/17734646-8-launch-faq-and-myths
- https://help.producthunt.com/en/articles/9883485-product-hunt-featuring-guidelines
- https://help.producthunt.com/en/articles/481909-how-can-i-get-access-to-post
- https://support.reddithelp.com/hc/en-us/articles/360043504051-Spam
- https://redditinc.com/policies/reddit-rules
- https://www.reddit.com/r/reddit.com/wiki/selfpromotion/
- https://www.reddit.com/r/ClaudeAI/ , https://www.reddit.com/r/ClaudeCode/ , https://www.reddit.com/r/codex/ , https://www.reddit.com/r/OpenAI/ , https://www.reddit.com/r/ChatGPTCoding/ , https://www.reddit.com/r/macapps/ , https://www.reddit.com/r/macapps/comments/1xo5ky1/ , https://www.reddit.com/r/opensource/ , https://www.reddit.com/r/commandline/ , https://www.reddit.com/r/programming/ , https://www.reddit.com/r/SideProject/
- https://lobste.rs/about
- https://dev.to/t/showdev , https://dev.to/terms , https://dev.to/guidelines-for-ai-assisted-articles-on-dev

Phân phối macOS
- https://docs.brew.sh/Package-Acceptance-Policy
- https://docs.brew.sh/Acceptable-Casks
- https://docs.brew.sh/Cask-Cookbook
- https://docs.brew.sh/Brew-Livecheck
- https://docs.brew.sh/Tap-Trust
- https://docs.brew.sh/How-to-Create-and-Maintain-a-Tap
- https://docs.brew.sh/Homebrew-Security-and-Supply-Chain
- https://docs.brew.sh/Analytics
- https://github.com/Homebrew/homebrew-cask/blob/HEAD/CONTRIBUTING.md
- https://developer.apple.com/documentation/security/app-sandbox
- https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution
- https://support.apple.com/guide/security/gatekeeper-and-runtime-protection-sec5599b66df/web
- https://github.com/serhii-londar/open-source-mac-os-apps/blob/master/CONTRIBUTING.md
- https://github.com/jaywcjlove/awesome-mac/blob/master/docs/CONTRIBUTING.md
- https://github.com/jaywcjlove/awesome-swift-macos-apps
- https://github.com/iCHAIT/awesome-macOS/blob/master/.github/contributing.md
- https://alternativeto.net/faq , https://alternativeto.net/terms/
- https://www.macupdate.com/help/submit-app
- https://setapp.com/developers

Hệ Claude Code và Codex
- https://code.claude.com/docs/en/plugin-marketplaces
- https://code.claude.com/docs/en/legal-and-compliance
- https://www.anthropic.com/legal/trademark-guidelines
- https://github.com/anthropics/claude-plugins-official
- https://github.com/anthropics/claude-code
- https://claude.com/docs/directory/publish
- https://claude.com/community
- https://support.claude.com/en/articles/15485501-submit-your-build-how-it-works-and-what-you-re-agreeing-to
- https://github.com/openai/codex , https://github.com/openai/codex/blob/main/docs/contributing.md
- https://community.openai.com/faq
- https://openai.com/brand/
- https://learn.chatgpt.com/docs/plugins
- https://github.com/hesreallyhim/awesome-claude-code/blob/main/CONTRIBUTING.md
- https://github.com/RoggeOhta/awesome-codex-cli/blob/main/CONTRIBUTING.md
- https://github.com/sindresorhus/awesome/blob/main/pull_request_template.md
- https://console.dev/selection-criteria
- https://changelog.com/news/submit

Nghiên cứu và post-mortem
- https://arxiv.org/abs/1606.04984
- https://arxiv.org/abs/1811.07643
- https://arxiv.org/abs/1908.04219
- https://cmustrudel.github.io/papers/fang2022twitter.pdf
- https://arxiv.org/html/2511.04453v1
- https://arxiv.org/html/2506.12643v1
- https://arxiv.org/abs/2412.13459
- https://enoei.github.io/papers/liu2022readme.pdf
- https://petertsehsun.github.io/papers/jss_2023_readme.pdf
- https://www.cs.cmu.edu/~ckaestne/pdf/icse18badges.pdf
- https://www.bookstackapp.com/blog/9000-stars-and-the-effects-of-hacker-news/
- https://jesseduffield.com/Lazygit-5-Years-On/
- https://dev.to/shouvik12/i-tracked-every-github-traffic-spike-for-my-open-source-llm-proxy-for-7-weeks-then-i-did-the-exact-39ln
- https://dev.to/fujibee/lessons-from-open-sourcing-a-cli-agent-messaging-layer-320-stars-in-a-week-1b75
- https://dev.to/krit83/i-launched-an-open-source-cli-tool-with-zero-audience-heres-what-happened-in-10-days-1d6g
- https://dev.to/battyterm/building-in-public-our-open-source-growth-dashboard-after-4-weeks-55hd
- https://dev.to/alex_barashkov/the-challenges-of-building-own-macos-app-1acd
