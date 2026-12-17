/* 《晴空水巷》主线剧情任务卡 · 数据整理自 docs/features/quest/main_story.md v0.3 */
(() => {
  'use strict';

  const STATUS = {
    playable: { label: '核心可玩', className: 'status-playable' },
    draft: { label: '核心可玩 · 含草案', className: 'status-draft' },
    future: { label: '第二卷 · 未制作', className: 'status-future' }
  };

  const lifeCards = [
    {
      id: 'life-01', step: '01', kicker: '从屋里推门出来', title: '先把一畦生菜种下去',
      summary: '不用先翻任务板。走到屋前菜箱，选生菜种子、播种、浇水，先知道“今天想吃饭”。',
      caption: '种下第一包生菜', tags: ['豆豆', '菜箱', '首日程'],
      status: 'playable',
      blocks: [
        { title: '现在怎么开始', lead: '新旅程醒来后可自由行动。屋前菜箱空着，背包里有 3 包生菜种子和水壶；第一次浇水还送 1 包蓝星花种子。', items: ['靠近菜箱按 E 选种与浇水；也可以跳过种菜直接去码头，不弹催办。', '生菜首茬需要 3 个浇水日；漏浇会推迟，不会因为没领邮件就停止生长。'] },
        { title: '豆豆的来信', quotes: ['屋前的菜箱还空着吗？走近按 E，选生菜，再浇水。浇足三天，第四天早上就能摘。别笑我多嘴，你外婆第一回也忘了浇水。'] },
        { title: '发芽之后', text: '真正播种后收到豆豆的「桥上那双泥手」：她在霓虹花园菜园桥，停稳后按 H 喊她，或按 N 先看邻居。新旅程第 2 天仍未播种，信会再提醒一次，只投一次。' }
      ]
    },
    {
      id: 'life-02', step: '02', kicker: '从土里抬头看见人', title: '认识居民，接到第一份委托',
      summary: '第一次和任一位居民谈完，阿汐会来信：末班船多了一位客人，想留你一份生菜做生菜卷。',
      caption: '阿汐想要一份菜', tags: ['阿海', '阿汐', '八位邻居', '首单'],
      status: 'playable',
      blocks: [
        { title: '现在怎么开始', text: '隔水问好与上岸拜访都算真实交谈；七位邻居各有自己的故事，阿汐不进亲近、送礼与生日表。见面顺序不限，先去找谁都成立。' },
        { title: '阿汐的委托 · 少一份生菜', lead: '她要的是 1 份蔬菜，不是整茬。收获两份，可以交一份、另一份自己留着或装箱。', items: ['奖励：12 瓶盖＋零件 1 个。', '按 L 打开「潮汐通信 TR-07」，回车读信，再预览并确认；或直接到屋前出货箱旁选「给阿汐送菜」，不看信也能交。', '它不占码头随机订单、个人好感委托或 07:00 出货；两条交菜路径只结算一次。'] },
        { title: '如果还没遇见人', text: '第 3 天仍没接首单会补一封信；没接单就收获生菜，也会收到同一委托。读信本身不会发奖励，确认交接才扣菜。' }
      ]
    },
    {
      id: 'life-03', step: '03', kicker: '第一次收成引出下一件事', title: '菜长慢了？海底有营养泥',
      summary: '收成后豆豆说，旧盆栽的肥泥沉在海底屋顶。下潜约 52 米，在补给箱底每天能取一份。',
      caption: '新苗少等一个浇水日', tags: ['豆豆', '家园潜水', '营养泥', '51.62 米'],
      status: 'playable',
      blocks: [
        { title: '现在怎么开始', text: '雨后不必等：首日就能从家园入水。按 C 定位「屋顶营养箱」，靠近后按 G 开盖；等盖开完再按 G 取临时氧气瓶，再按 G 取箱底营养泥。' },
        { title: '营养箱在哪', lead: '复用家园原有首个补给箱位置，水下约 51.62 米，初级装备可达；不增加新摆位，也不动原来的三处普通土壤点。', items: ['每个游戏日一份，满包时箱底保留名额与实物，不吞掉。', '营养泥是普通材料，不卖瓶盖；不代替浇水。'] },
        { title: '回来怎么用', text: '新播种、还没第一次生长、剩余超过一个浇水日的苗，在菜箱按 E 选「施营养泥」，消耗 1 份，从 3 个浇水日减为 2 个。每株只能用一次；已长过一晚的苗留给下一茬。' },
        { title: '信件如何接上', quotes: ['花盆都冲走了，泥倒在箱底攒了好多年。家园下潜按 C 找「屋顶营养箱」，约 52 米。靠近按 G 开箱、取瓶，再按 G 采泥。一天只够一份。', '带回来，趁新苗还没长，给它施上。'] }
      ]
    },
    {
      id: 'life-04', step: '04', kicker: '想游得更久，也想潜得更深', title: '攒零件与瓶盖，升级潜水装备',
      summary: '阿海留了初级装备和升级办法。每一级永久增加可达深度与水下停留时间，但不会把地图真正变深。',
      caption: '96 → 110 → 225 米', tags: ['阿海', '装备三级', '耗氧倍率', '零件'],
      status: 'playable',
      blocks: [
        { title: '现在有三档设备', table: { head: ['潜水装备', '限深', '耗氧', '升级花费'], rows: [['初级潜水装备', '96 米', '基准 100%', '开局可用，不收费'], ['加固潜水装备', '110 米', '基准 80%', '16 瓶盖＋零件 1 个'], ['深潜装备', '225 米', '基准 60%', '32 瓶盖＋零件 2 个']] } },
        { title: '办理与边界', items: ['阿海的装备信兼作设备页。首单给第一个零件，其余可在顶层牧场找阿海打捞，标准份额是木板 3、零件 2。', 'L 打开信，选中设备内容，确认升级才从随身库存扣费；缺料只显示还差什么。', '深度每潜锁定在入水时，临时节氧器另乘 0.74；家园实际物理底仍为 120 米。'] },
        { title: '没读信也能先潜水', text: '正经下水就会记下初级装备；真正带回东西也能触发。第一潜没有升级门槛，初级即可完成屋顶营养泥和 8 件屋顶收藏品。' },
        { title: '阿海的来信', quotes: ['镜带我换过了，先用初级的。上船停稳，按 Alt 选潜水。升级用随身零件，顶层牧场找我打捞就有。'] }
      ]
    },
    {
      id: 'life-05', step: '05', kicker: '水不是处处都温柔', title: '分清水域里的危险鱼',
      summary: '家园浅水可以安心找东西；外海浅水才有鲨鱼，到 100 米以下的深水要留意梭鱼。',
      caption: '预警时离开原位', tags: ['家园安全', '外海鲨鱼', '深水梭鱼', '扣氧'],
      status: 'playable',
      blocks: [
        { title: '哪里会遇见', table: { head: ['水域', '危险种类', '接触扣氧'], rows: [['家园与其它内陆浅水', '无攻击性鱼类', '—'], ['外海 zone5、远海断街 zone4 的浅水', '鲨鱼', '12'], ['任何深度达到 100 米的危险水域', '梭鱼', '16']] } },
        { title: '撞见之前，有反应时间', text: '鱼先出现约 2.4 秒预警，再冲向它锁定时的原位；横向游开就能躲。冲刺结束进入冷却，10 秒内不会连续贴身触发；实体墙会挡住冲刺。' },
        { title: '不是战斗任务', text: '没有为这一段加武器，也不要求打败鱼。撞到只扣本次缺氧；照顾氧气，按原规则上浮。鲨鱼在本版做过逻辑与避让验证，实拍验收只见深水梭鱼。' }
      ]
    },
    {
      id: 'life-06', step: '06', kicker: '从水里带上来的不只是风景', title: '带回旧物，灯伯按品相收购',
      summary: '真正带进背包并正常返航的老式物件会引出灯伯。完好的能当场换瓶盖，老旧破损的先指路阿海。',
      caption: '完好直卖 · 破损先修', tags: ['灯伯', '20 款收藏品', '当面交易', '品相'],
      status: 'playable',
      blocks: [
        { title: '现在怎么开始', text: '水下靠近收藏品按 G 拾取，要能放进本次 8 格电包和 24 格背包。空手回来、途丢掉或氧气耗尽时未保住的，不触发“带回了”线索。' },
        { title: '顶层牧场找灯伯', items: ['进入「灯火与档案 → 收购收藏品」，可只看报价不勉强出售。', '完好与已修复件列明瓶盖，确认一次直接成交，不等到次日七点；老旧件会告诉哪里坏了，建议找同层阿海修理。', '旧出货箱渠道仍然保留，可按原品相折价在 07:00 结算，不强制你直接卖给灯伯。'] },
        { title: '灯伯的来信', quotes: ['完好和修好的，当面点清瓶盖。只想问价也成，不卖我不留。', '老旧、破损的，我不压价收。拿到同层阿海的整理台，选「打捞与修理」再看「修理旧物」。'] }
      ]
    },
    {
      id: 'life-07', step: '07', kicker: '卖掉以后，它还可以留下', title: '修好一只壶，或给家里留个位置',
      summary: '老物件可以找阿海按配方修好；喜欢的也能带回卧室陈设、自留或送给懂的邻居。第一次真正做了，才会被记住。',
      caption: '修、送、摆、留，都算数', tags: ['阿海', '灯伯', '卧室', 'I 装饰', '去向'],
      status: 'playable',
      blocks: [
        { title: '修理是一门要算料的活', text: '例如老旧搪瓷茶壶只需零件 1 个，破损茶壶要 2 个；不同物件需要零件、木板或玻璃。缺料只告诉实缺，不扣原件。只说想帮忙、没有随身坏件时，还能帮阿海修公用壶（零件 1 个），修好归整理台，不生成可卖藏品。' },
        { title: '自己选它的去处', items: ['自留：在笔记记下“我先留着”，不会锁住原件。', '陈设：回卧室按 I 装饰，在地上或空柜面实际摆好。', '出售：完好或已修复件可找灯伯当面卖；已修复件也保留晨间出货记录。', '送人：七位合适邻居收到后各自回应，有真实额度与亲近，不在家复制第二件。'] },
        { title: '成交后的来信', quotes: ['瓶盖收好。下次捞着喜欢的，带回卧室按 I，选「装饰」，地上、空柜面都能试摆。', '有些东西，早上睁眼就能看见，比卖给我划算。'] }
      ]
    },
    {
      id: 'life-08', step: '08', kicker: '有了一件想留的东西，也就需要一个家', title: '摆不下就扩屋，再写自己的回信',
      summary: '木屋不够大，去隧道街一楼先听木头叔报价。当问候、旧物去向与待客位置都有了，终章就在家里等你。',
      caption: '扩主卧，也为来人留个地方', tags: ['木头叔', '扩屋', '八人问候', '第九幅画'],
      status: 'playable',
      blocks: [
        { title: '木屋扩起来', lead: '一级升二级：20 瓶盖、木板 4、零件 2，施工 18 秒；二级升三级：45 瓶盖、木板 9、零件 5，施工 30 秒。', items: ['先报价、自己决定何时动工；缺料不扣钱，不扩屋也能修好阳光房梯子，上露台看回家的路。', '扩屋后回一次家才算看过新房间。没有提前做陈设、全买材料或完成全部七人故事的必要。'] },
        { title: '信件与手记分工', text: '灯伯成交后若是仍住一级屋，木头叔会来信说“先看报价，不用急着付钱”。N → 第九幅画只记录真实经历：带回、修好、去向、回访和写完的回信。' },
        { title: '什么时候能写第九幅画', text: '八人问候齐、有一次实际旧物去向（包括完好件成交或陈设）或交回公用壶、有一处看过的待客位置。三个条件不分先后，只在屋内主动打开手记写回信，不打断生活。' }
      ]
    }
  ];

  const chapters = [
    {
      id: 'ms-00', when: '开场 · 第一段可跳过独白', title: '不用上班了', question: '不用上班了。那我今天愿意做什么？',
      summary: '从加班梦里推门见海，听完旅人的抱怨，回到自由生活。', tags: ['现行开场', '旅人独白', '无新增草案'], status: 'playable',
      live: '开场加命名、外观与登记；梦里的加班、继承信、卧室醒来、推门见海和三段独白已接现行入口。',
      blocks: [
        { title: '场景', text: '办公室的雨声、纸风车、卧室门缝的光，梦里以为继承一整座农场；醒来推门，只有一片海。黑幕展开先看水面，再听见旅人说话。' },
        { title: '现行原句', quotes: ['对哦！海水已经把世界都淹没好多年了呢！太好了！不用工作了！', '把船票夹进笔记，去跟邻居们打声招呼吧。咕——想吃外婆的生菜卷了。四面全是水，我还得去浇水？！'] },
        { title: '交接给玩家', text: '读完或跳过后回到自由操作。船票说的「累了，就回来睡一觉」只是家常话，不弹大任务板拦路；可以先去种菜、码头、访友或下水。' }
      ]
    },
    {
      id: 'ms-01', when: '开场至第一晚 · 可自由行动', title: '最嫩的那一片', question: '我种下的东西，今天会怎么长大？',
      summary: '屋前先种一畦，收成后把菜分给阿汐和自己；三种开局心声仍留作补写。',
      tags: ['播种与浇水', '阿汐生菜卷', '三种心声（草案）'], status: 'draft',
      live: '现行入口是屋前播种、浇水、认识居民、阿汐首单和营养泥线索，可提前做，也可从访友或下水开局。',
      blocks: [
        { title: '现在怎么玩', text: '首日 80 瓶盖、3 包生菜种子和水壶。先种生菜或先去码头都行；第一次浇水得蓝星花种子，3 个浇水日、第 4 天早上收 2 份生菜。收到豆豆的「桥上那双泥手」后去见面，阿汐会请玩家留 1 份做生菜卷。' },
        { title: '草案 · 第一页心声', lead: '玩家先做成什么，笔记第一页就从哪里写起；三句只选最先发生的一句，不在便笺叠第二排任务。', table: { head: ['第一件做成的事', '旅人随手写下的话', '下一条线索'], rows: [['浇水', '“说好只浇一箱的。种袋里怎么还有花？”', '蓝星花种子与票上的小瓶子'], ['捞浮木', '“外婆打的结。拆了才知道，里头还夹着两块。”', '木板够了看梯，不够照实记差额'], ['潜水后上浮', '“我卧室底下，原来也有人开窗晒被子。”', '找会给旧东西记出处的人']] } },
        { title: '收束与边界', text: '这些开局心声和以后“最嫩的那片……我站在菜箱边上就想吃了”的补句还没做进实机；实机现在通过首程便笺、潮汐通信和真实收获记录进程，不从背包拿菜，由玩家决定留不留。' }
      ]
    },
    {
      id: 'ms-02', when: '首日可起 · 贯穿全卷、顺序自由', title: '八颗糖', question: '这幅小画是谁画的？他们为什么都记得我？',
      summary: '船票背面八幅画各有认领，先见先听；第八人说完，外婆的话完整留下。',
      tags: ['八位邻居', '船票', '初见回忆', '独立收束'], status: 'playable',
      live: '八位居民的初谈、船上与岸上指路、初次回忆和第八人结束语已接现行船票；阿汐可先或最后，不能替其他人讲答案。',
      blocks: [
        { title: '现行结构', text: 'N → 邻居任选一位指路。船老大、豆豆、阿汐隔水停船也能问候，其余需上岸；见到、看见气泡或中途退出都不算，完整结束才收下这幅小画。' },
        { title: '现行原句', quotes: ['船老大：我说那怎么拴得住船？她说，傻呀，孩子又不是回来上工的。想走就走，想回来我去接。', '木头叔：她说，谁说给人坐的？放门边，搁一碗热汤，腾出两只手来抱人。嘿，害我白量半天。'] },
        { title: '第八人说完', quotes: ['八个人，八颗糖。我把船票翻来覆去，终于读懂了外婆托他们带的那句话。', '“回来啦？汤还热着呢。”'] },
        { title: '不续问号', text: '八人条到此独立收束，不在同一页加第九个问号。第九幅画写在下一张空白便笺上，不要求先种菜、收成、送礼或听完个人故事。' }
      ]
    },
    {
      id: 'ms-03', when: '第一次真正带回东西 · 建议第 1–4 天', title: '壶里有一片海', question: '这个东西还有人用吗？我舍得花零件修吗？',
      summary: '从潜水返航、旧物入包，到灯伯收购或阿海维修的分岔；甲板上的一场倒水短戏还没制作。',
      tags: ['返航实物', '灯伯与阿海', '茶壶示例', '倒水短戏（草案）'], status: 'draft',
      live: '只记正常返航且实际留住的物品，空包、丢弃、缺氧遗失不算；旧档已有的旧物可直接查看，不伪造下潜。完好件能直去灯伯或卧室，老旧、破损件收「先别扔」指路阿海。',
      blocks: [
        { title: '现行衔接', text: '真正带回第一件旧物后，灯伯来信“收旧物，带故事的也收”，老旧或破损另有维修信。支持任意样例物件，不规定第一件必须是茶壶或永远水下的某一格；正常上浮保留，经电包与背包检查。' },
        { title: '草案 · 甲板短戏与选择', lead: '现有实装直接转到笔记与职业入口，下面不是已播放的演出。', items: ['短戏：旅人把壶倒过来，海水流完，壶里还留一声很轻的响动；再倒一次，什么也没掉下来。', '选择「我想修好它」看检查单；「先晾一晾」保留原件退回。换成别件就按件描述，不播倒水声。', '物件已经卖掉或遗失后，不提“手里的”，可从下一件或阿海练习件进入 04。'] },
        { title: '草案对白', quotes: ['旅人：你也晕船啊？', '阿海（下次在整理台见面）：提梁松了。你听，按着这头……没声了吧？', '旅人：你知道是谁家的？', '阿海：不知道。先写捞到的地方。认得这种壶的人，不一定就丢过这把。'] }
      ]
    },
    {
      id: 'ms-04', when: '第一次想修好旧物 · 见阿海后', title: '烧开了也不响', question: '我愿意为它花零件吗？缺了什么，能不能先放着？',
      summary: '阿海在整理台按真实材料检查、修理；公用壶作兜底。修壶的特写短戏仍是草案。',
      tags: ['打捞与修理', '人物对白', '公用壶', '修壶短戏（草案）'], status: 'draft',
      live: '读完阿海初见即可在「打捞与修理 → 修理旧物」查随身老旧、破损藏品和缺料。确认才扣对应材料与原物；不要求交出日志匣、接近 200 或先认识船老大。修好归玩家，练习公用壶另计一次不刷礼物。',
      blocks: [
        { title: '现行例子', text: '老旧茶壶要零件 1 个，破损茶壶要零件 2 个；每件还须随身原物 1 件。零件不足可去打捞、帮阿海代工或先搁置。公用壶仅零件 1 个，存在笔记本里，不碰玩家库存、不生成可卖物。' },
        { title: '草案 · 修好的特写', quotes: ['提梁稳了。阿海拿起壶盖，摸了摸盖上的小孔，没再往工具箱里找东西。', '旅人：还少个会响的嘴儿？', '阿海：这种壶本来就不响。以前在船上，谁说烧水，谁就得在旁边坐着。', '旅人：怪不得你坐下了。', '阿海：……我在检查。你要是也没事，那边有凳子。'] },
        { title: '确认与拒绝', text: '实装会先列原品相、用料、缺少项和修后用途；缺料只报实缺。确认前不扣物；成功后原件变成「已修复」并在修理页听到对应阿海的短句。上述完整表演和凳子小动作未在实机演出。' }
      ]
    },
    {
      id: 'ms-05', when: '修好第一件以后 · 建议第 1–2 周', title: '你还记得这一只吗', question: '想把它送给谁，还是留给自己？',
      summary: '第一次去向自留、陈设、出售、送人或公用壶；七位邻居各记得收到的实物。',
      tags: ['首次去向', '七人认礼', '阿海双杯', '扩写稿件（草案）'], status: 'draft',
      live: '修理完成后可自留、在卧室陈设、找灯伯或装箱出售、送七位邻居，也可修公用壶。首次去向只记一次，之后收回、再送同款不抹去；正式赠礼读收件人真实回应和亲近变化，不重复结算。',
      blocks: [
        { title: '草案 · 去向叙事样稿', table: { head: ['去向', '首版怎么记录', '草案扩写'], rows: [['留在身边', '笔记选「我先留着」，不动库存', '“头一回有人修完东西，没问我值多少钱。”'], ['摆进屋里', '装饰模式实际摆好', '笔记画下它靠窗的样子'], ['卖掉', '灯伯当面成交或对应已修复件晨间收据', '阿店：“拿到壶先晃两下，没响，乐了。”'], ['送人', '七位收礼人正式收下并给回应', '读到本人专属第一次认礼'], ['公用壶', '阿海处实际修好并交还', '“今天我看着火。明天……再说。”']] } },
        { title: '认出的是一种用法，不一定是失主', text: '同一类物件可以送不同人，不是唯一配对题；例如黄铜罗盘给船老大，木玩具船给木头叔，小浇水壶给豆豆，提灯给灯伯，花瓶给小花，储钱罐给阿店。收过同款后说近况，不重演初见。' },
        { title: '送阿海 · 后续双杯已接入', quotes: ['旅人：那只壶，给你。下次我来，水能开了吗？', '阿海：刚修好就送回来？……行。你先坐，我去洗两个杯子。', '再见：这回我没忘看水。倒是洗了三个杯子。多的那个先放着。'] },
        { title: '草案与边界', text: '上表的扩写心声/阿店短句并未全部逐字演出；实机有通用去向手记、实际收件人回应和好感变化。收下自己修复的茶壶才会说“刚修好就送回来”，退回礼物页不算回访；尚未和解不点破第三只杯子，听完返航故事才会补“船老大嫌这杯小”。' }
      ]
    },
    {
      id: 'ms-06', when: '有了去向以后 · 建议第 1–2 周', title: '门口别摆满', question: '家里哪儿能再放一把凳子？真的需要现在扩屋吗？',
      summary: '有旧物去向以后，笔记会指向木头叔与实际扩屋；扩完要回屋看。完整三房比划短戏仍待制作。',
      tags: ['木头叔', '木屋 Lv.2', '回屋切场', '阳光房露台', '比划短戏（草案）'], status: 'draft',
      live: '有了真实去向，笔记提示现有瓶盖和扩主卧花费；木头叔报实际价、取消与缺料不扣钱、施工后回家才算见过新空间。木屋二级及以上会认可已有进展；不扩可修阳光房梯子上露台看回家的路。',
      blocks: [
        { title: '现实的取舍', lead: '第一次扩主卧 20 瓶盖、木板 4、零件 2，施工 18 秒；第二次扩至三房 45 瓶盖、木板 9、零件 5，施工 30 秒。初始 80 瓶盖不必先买材料才能看报价。', items: ['木板与零件同阿海修旧物竞争，瓶盖也能买种子、花种、玻璃或升船。', '先看报价、缺料或决定再等几天都不算失败。'] },
        { title: '草案 · 门口量凳子的短戏', text: '木头叔第一次报价的进一步演出样稿还没做成有动画的实机过场；现行报价与便笺保留“先留个位置”的意思。', quotes: ['木头叔：你拎着壶。我递你一碗汤。好，现在掏钥匙。', '旅人：……你先帮我拿一下。', '木头叔：你看，咱还没量房子呢，就量出一张凳子的位置了。'] },
        { title: '竣工与被接住', text: '木屋至少 Lv.2 并完工，第一次回屋看到扩出的空间，收到木头叔便笺：“铅笔找着了。在耳朵上。门边那块，我没替你摆。”不擅自替你摆家具。修阳光房梯（木板 5）或再休整（木板 8、土 2、玻璃 1）也保留；修梯可上看海，不等于房屋升级或四级二楼。' }
      ]
    },
    {
      id: 'ms-07', when: '多次回访后 · 按真实关系穿插', title: '绕路的那一夜', question: '为什么有人绕路去接人，却不肯一起看航图？',
      summary: '船老大和阿海各自讲完两段并交出真实委托后，关系够近、在合适时间见面，能打开对清返航误会的双人戏。',
      tags: ['船老大', '阿海', '双人戏 A', '前后照应（草案）'], status: 'draft',
      live: 'route_1、echo_1 各自开个人委托（回程浮标缆绳、日志匣扣零件），读完 route_2、echo_2 并双方交出委托、关系 ≥ -30 可在 10:00–21:30 看双人戏 A。route_2 两种答法分别 +10/+5，从 -35 都能越线。',
      blocks: [
        { title: '现行正戏 · 不是玩家替他们和解', quotes: ['阿海：是我漏看了返航信号，不是你的绳结松。你还回来找我，我却一直没解释，对不住。', '船老大：我也光顾生气，没问清楚。现在把各自记得的摆出来，别再互相猜了。'] },
        { title: '草案 · 再看航图前的照应', text: '曾看过阿海画的虚线，后来再次停船，旅人忍不住说“照这张图划，直着走明明近得多。”这是新增前后照应文本，未实装；不提前揭破谁漏看信号，船级或是否送罗盘都不能替代两人自己对话。' },
        { title: '原有余韵仍在', text: '真正读到 route_3 才出现“停靠表最后一行，我原来写的是「末班」。想了想，改成「见到灯再走」。”若先到终章，窗边先留空杯，和解后再来读第三只杯子来历；不要求凑到 800 亲近也能走到自己的结尾。' }
      ]
    },
    {
      id: 'ms-08', when: '多次回访后 · 可在第一卷结束后慢补', title: '空一格也有用', question: '一条路、一块地、一格货，该给谁留着？',
      summary: 'B/C/D 三组双人戏各有实际入口；把三人的和好画成回家路上的新增小戏，目前仍是草案。',
      tags: ['灯伯×木头叔', '豆豆×小花', '小花×阿店', '回家片段（草案）'], status: 'draft',
      live: '三条双人事件可乱序，各自有前置：双方读完第二段并交完本人委托，关系与时段达标（B 75 / 17:00–24:00；C 60 / 06:00–17:00 晴或多云；D 45 / 10:00–17:00，也受休息限制）。完成后有实际关系变化和笔记进度；未和解不会写已和解。',
      blocks: [
        { title: '草案 · 回家路上的三段小戏', table: { head: ['现行矛盾', '新增分镜 · 尚未实装', '留下的笔迹'], rows: [['B · 长凳挡住推车', '木头叔“再挪半掌？”灯伯“让推车的人走一遍。”车轮过去，铅笔才落下', '凳脚下添两道车辙，不改玩家真家具'], ['C · 豆豆怕花挤口粮', '豆豆“这包真是花。上一包才是生菜。”小花“两个袋都写，你别又拿湿手接！”', '蓝星花下添播种日，区分无名生菜与花种'], ['D · 花瓶漏水与干货', '阿店“借的篮子还没回来。”小花“那空格别填，下趟一起带来。”', '货单最后一格留白']] } },
        { title: '收束', text: '草案按哪段先完成就先添哪一笔，三段都可在第一卷终章后慢慢补，不替玩家种地、送货或搬家具。实机目前做到实际双人事件、关系与故事门槛，未播放上面这三段新增回家分镜。' }
      ]
    },
    {
      id: 'ms-09', when: '第一卷收束 · 三个条件各自达成后在家里打开', title: '第九幅画', question: '我想画下什么，让下一个人知道这里可以停船？',
      summary: '八幅小画都听过，手边有真实旧物去向，屋里有一处待客地方；在屋内自愿落笔三种回信，再去咖啡屋听阿汐回声。',
      tags: ['八人问候', '旧物去向', '待客位置', '三种回信', '进门前默笔（草案）'], status: 'draft',
      live: '三个事实齐备时只在家里的手记添一句“背面还空着”。选择草稿仅预览，“写下这句话”才提交；回信原句留在纸上。实际回访阿汐才听回声，中断可重听、听完不重复加奖，不自动切到咖啡屋。',
      blocks: [
        { title: '进入条件（不分先后）', items: ['八位居民完整问候已记下，八幅画齐。', '有一次真实旧物去向：自留、陈设、成交、赠礼等任意一次；或用修好并交回公用壶替代。', '有一处亲自看过的待客位置：扩屋后实际回屋，或修好阳光房梯后亲自上露台。'] },
        { title: '三种信与回复 · 已实装', table: { head: ['画下', '信上的字', '阿汐下一次见面的回声'], rows: [['一盏矮灯', '到了就敲门，钥匙孔在亮的地方。', '我从水上看见了。你家那盏，比别人的都低一点。'], ['一张矮凳', '东西先放下。两只手都空了再进来。', '那我就敢端两碗去了。以前总要分两趟。'], ['一片皱生菜', '最嫩的那片给你。第二嫩的我先吃了。', '我看了两遍。你还特意把第二片画大了。']] } },
        { title: '落笔后的句子', quotes: ['今天换我等。晚一点也行。'] },
        { title: '草案 · 落笔前的场景与第二卷引子', text: '纸、墨、空桶碰栏杆和在“末班”二字前停顿的演出尚未制作；实机是笔记预览与确认。下表最后一行是第二卷预告，不属于已完成内容。', quoteNote: '以下为编剧草案', quotes: ['旅人：我怎么也开始听船声了。', '第二卷引子：看见你画的灯了。再往东，还有地方能靠吗？'] }
      ]
    },
    {
      id: 'ms-10', when: '第二卷预想引子 · 尚无新海域实景', title: '再往东，还有地方能靠吗', question: '如果我留下的灯，也成了一个陌生人回家的路标？',
      summary: '这是第一卷结尾预留的下一程，不是新章节实装。尚无能实际停靠、取材和复兴的新海域。',
      tags: ['第二卷引子', '待制作', '后续海域'], status: 'future', draftOnly: true,
      live: null,
      draftNotes: '当前不显示通往空地图的箭头，也不让停靠表变成无法完成的追踪目标。',
      blocks: [
        { title: '草案内容', text: '下一次看见停靠表，表边多一行陌生的字：“看见你画的灯了。再往东，还有地方能靠吗？”如果终章选画凳或生菜，预告句分别呼应“听说那儿能放下担子”或“听说那儿有菜吃”。' },
        { title: '实装前提', items: ['后续海域必须先能实际靠泊、探索与取材。', '区域复兴要有真实可操作的目标与结算，而不是只换一句信文或空箭头。', '在新地图与规则尚未做出来之前，它只在剧情稿里保留。'] }
      ]
    }
  ];

  const replies = [
    { name: '画一盏矮灯', text: '“到了就敲门，钥匙孔在亮的地方。”', echo: '“我从水上看见了。你家那盏，比别人的都低一点。”' },
    { name: '画一张矮凳', text: '“东西先放下。两只手都空了再进来。”', echo: '“那我就敢端两碗去了。以前总要分两趟。”' },
    { name: '画一片皱生菜', text: '“最嫩的那片给你。第二嫩的我先吃了。”', echo: '“我看了两遍。你还特意把第二片画大了。”' }
  ];

  const $ = (sel, root = document) => root.querySelector(sel);
  const el = (tag, className, text) => {
    const node = document.createElement(tag);
    if (className) node.className = className;
    if (text !== undefined) node.textContent = text;
    return node;
  };

  function statusPill(status) {
    const info = STATUS[status];
    return el('span', `status-pill ${info.className}`, info.label);
  }

  function renderLife() {
    const root = $('#life-grid');
    root.replaceChildren();
    for (const item of lifeCards) {
      const button = el('button', 'life-card');
      button.type = 'button';
      button.dataset.card = item.id;
      button.setAttribute('aria-label', `打开任务卡：${item.title}`);
      const top = el('div', 'life-card-top');
      top.append(el('span', 'life-card-no', `生活卡 ${item.step}`), el('span', '', item.kicker));
      const title = el('h3', 'life-title', item.title);
      const desc = el('p', '', item.summary);
      const foot = el('div', 'life-card-foot');
      foot.append(el('span', '', item.caption));
      button.append(top, title, desc, foot);
      root.append(button);
    }
  }

  function searchText(card) {
    return [
      card.id, card.title, card.question || '', card.summary || '', card.when || '', card.kicker || '',
      ...(card.tags || []),
      ...(card.blocks || []).flatMap((b) => [b.title || '', b.text || '', b.lead || '', b.quoteNote || '', ...(b.items || []), ...(b.quotes || []),
        ...(b.table ? [...b.table.head, ...b.table.rows.flat()] : [])])
    ].join(' ').toLowerCase();
  }

  let activeFilter = 'all';
  let activeQuery = '';

  function filteredCards() {
    const tokens = activeQuery.trim().toLowerCase().split(/\s+/).filter(Boolean);
    return chapters.filter((card) => {
      const matchesFilter = activeFilter === 'all' ||
        (activeFilter === 'playable' && card.status !== 'future') ||
        (activeFilter === 'draft' && card.status === 'draft') ||
        (activeFilter === 'future' && card.status === 'future');
      if (!matchesFilter) return false;
      const hay = searchText(card);
      return tokens.every((token) => hay.includes(token));
    });
  }

  function renderChapters() {
    const root = $('#chapter-grid');
    const visible = new Set(filteredCards().map((c) => c.id));
    root.replaceChildren();
    for (const item of chapters) {
      const button = el('button', 'chapter-card');
      button.type = 'button';
      button.dataset.card = item.id;
      button.dataset.status = item.status;
      if (!visible.has(item.id)) {
        button.classList.add('is-hidden');
        button.tabIndex = -1;
      }
      button.setAttribute('aria-label', `打开 ${item.id.toUpperCase()}：${item.title}`);
      const top = el('div', 'card-topline');
      top.append(el('span', 'card-id', item.id.toUpperCase()), statusPill(item.status));
      const title = el('h3', 'card-title', item.title);
      const when = el('p', 'card-when', item.when);
      const q = el('p', 'card-question', item.question);
      const tags = el('div', 'card-tags');
      item.tags.forEach((t) => tags.append(el('span', 'card-tag', t)));
      button.append(top, title, when, q, tags);
      if (item.live) {
        button.append(el('p', 'card-play', item.live));
      }
      if (item.draftNotes) {
        button.append(el('p', 'card-draft-note', item.draftNotes));
      }
      const foot = el('div', 'card-foot');
      foot.append(el('span', '', item.status === 'future' ? '仅剧情稿 · 等待下一卷' : '查看任务详情'));
      button.append(foot);
      root.append(button);
    }
    const allCount = chapters.length;
    const counts = {
      all: allCount,
      playable: chapters.filter((c) => c.status !== 'future').length,
      draft: chapters.filter((c) => c.status === 'draft').length,
      future: chapters.filter((c) => c.status === 'future').length
    };
    document.querySelectorAll('.filter-chip').forEach((chip) => {
      const key = chip.dataset.filter;
      const span = chip.querySelector('span');
      if (span && key in counts) span.textContent = counts[key];
      chip.classList.toggle('is-active', key === activeFilter);
      chip.setAttribute('aria-pressed', key === activeFilter ? 'true' : 'false');
    });
    $('#chapter-count').textContent = `显示 ${visible.size} / ${allCount} 张`;
    $('#chapter-empty').hidden = visible.size > 0;
  }

  function renderReplies() {
    const root = $('#reply-grid');
    root.replaceChildren();
    for (const r of replies) {
      const card = el('article', 'reply-card');
      const head = el('div', 'reply-head');
      head.append(el('h3', 'reply-name', r.name), el('span', 'reply-stamp', '现行实装'));
      card.append(head, el('p', 'reply-letter', r.text), el('p', 'reply-echo', r.echo));
      root.append(card);
    }
  }

  // ---------- 任务卡详情 ----------
  const dialog = $('#card-dialog');
  const dialogBody = $('#dialog-body');
  const dialogId = $('#dialog-id');
  const dialogStatus = $('#dialog-status');
  const dialogTitle = $('#dialog-title');
  const dialogQuestion = $('#dialog-question');
  const dialogPosition = $('#dialog-position');
  const dialogPrev = $('#dialog-prev');
  const dialogNext = $('#dialog-next');
  let currentCard = null;
  let lastTrigger = null;

  const allCards = [...lifeCards, ...chapters];
  const cardMap = new Map(allCards.map((c) => [c.id, c]));

  function addBlock(root, heading, build) {
    const section = el('section', 'detail-block');
    section.append(el('h4', '', heading));
    build(section);
    root.append(section);
  }

  function fillCard(card) {
    dialogId.textContent = card.id.startsWith('life-') ? `生活主线 ${card.step} / ${lifeCards.length}` : card.id.toUpperCase();
    dialogStatus.textContent = STATUS[card.status].label;
    dialogStatus.className = `status-pill ${STATUS[card.status].className}`;
    dialogTitle.textContent = card.title;
    dialogQuestion.textContent = card.question || card.summary;
    dialogBody.replaceChildren();
    const meta = el('div', 'detail-meta');
    const whenText = card.when || card.kicker;
    if (whenText) meta.append(el('span', '', whenText));
    (card.tags || []).forEach((t) => meta.append(el('span', '', t)));
    dialogBody.append(meta);

    if (card.live) {
      addBlock(dialogBody, card.id.startsWith('life-') ? '现行玩法与边界' : '已实装的部分', (sec) => {
        sec.append(el('p', 'detail-lead', card.live));
      });
    } else if (card.draftNotes) {
      addBlock(dialogBody, '现状边界', (sec) => sec.append(el('p', 'detail-lead', card.draftNotes)));
    }

    for (const block of card.blocks || []) {
      addBlock(dialogBody, block.title, (sec) => {
        if (block.lead) sec.append(el('p', 'detail-lead', block.lead));
        if (block.text) sec.append(el('p', '', block.text));
        if (block.items) {
          const ul = el('ul');
          block.items.forEach((i) => ul.append(el('li', '', i)));
          sec.append(ul);
        }
        if (block.table) {
          const wrap = el('div');
          const t = el('table', 'detail-table');
          const head = el('thead');
          const hr = el('tr');
          block.table.head.forEach((h) => hr.append(el('th', '', h)));
          head.append(hr); t.append(head);
          const body = el('tbody');
          block.table.rows.forEach((row) => {
            const tr = el('tr');
            row.forEach((cell, idx) => tr.append(el(idx === 0 ? 'th' : 'td', '', cell)));
            body.append(tr);
          });
          t.append(body); wrap.append(t); sec.append(wrap);
        }
        if (block.quotes) {
          if (block.quoteNote) sec.append(el('p', '', block.quoteNote));
          const quote = el('blockquote');
          block.quotes.forEach((q) => quote.append(el('p', '', q)));
          sec.append(quote);
        }
      });
    }

    const context = card.id.startsWith('life-') ? lifeCards : chapters;
    const visible = card.id.startsWith('life-') ? context : filteredCards();
    const list = visible.some((c) => c.id === card.id) ? visible : context;
    const idx = list.findIndex((c) => c.id === card.id);
    dialogPosition.textContent = `${idx + 1} / ${list.length}`;
    dialogPrev.disabled = list.length < 2;
    dialogNext.disabled = list.length < 2;
    dialogPrev.dataset.target = list[(idx - 1 + list.length) % list.length].id;
    dialogNext.dataset.target = list[(idx + 1) % list.length].id;
    dialogBody.scrollTop = 0;
  }

  function openCard(id, trigger = null) {
    const card = cardMap.get(id);
    if (!card) return;
    currentCard = card;
    if (trigger) lastTrigger = trigger;
    fillCard(card);
    if (!dialog.open) {
      if (typeof dialog.showModal === 'function') dialog.showModal();
      else dialog.setAttribute('open', '');
      document.documentElement.style.overflow = 'hidden';
    }
    // 让详情弹层在当前任务组里可以前后翻阅。
    $('#dialog-close').focus({ preventScroll: true });
  }

  function closeCard() {
    if (!dialog.open) return;
    if (typeof dialog.close === 'function') dialog.close();
    else { dialog.removeAttribute('open'); dialog.dispatchEvent(new Event('close')); }
  }

  dialog.addEventListener('close', () => {
    document.documentElement.style.overflow = '';
    if (currentCard && location.hash === `#${currentCard.id}`) {
      history.replaceState(null, '', location.pathname + location.search);
    }
    const target = lastTrigger && document.contains(lastTrigger) && lastTrigger.offsetParent !== null
      ? lastTrigger
      : document.querySelector(`[data-card="${currentCard ? currentCard.id : ''}"]`);
    if (target) target.focus({ preventScroll: true });
  });
  $('#dialog-close').addEventListener('click', closeCard);
  dialogPrev.addEventListener('click', () => { const id = dialogPrev.dataset.target; if (id) { currentCard = cardMap.get(id); fillCard(currentCard); if (location.hash) history.replaceState(null, '', `#${currentCard.id}`); } });
  dialogNext.addEventListener('click', () => { const id = dialogNext.dataset.target; if (id) { currentCard = cardMap.get(id); fillCard(currentCard); if (location.hash) history.replaceState(null, '', `#${currentCard.id}`); } });
  dialog.addEventListener('click', (ev) => { if (ev.target === dialog) closeCard(); });

  // 卡片点击、筛选、搜索与 URL 锚点
  document.addEventListener('click', (ev) => {
    const cardBtn = ev.target.closest('[data-card]');
    if (cardBtn && (cardBtn.classList.contains('life-card') || cardBtn.classList.contains('chapter-card'))) {
      openCard(cardBtn.dataset.card, cardBtn);
      if (location.hash !== `#${cardBtn.dataset.card}`) history.replaceState(null, '', `#${cardBtn.dataset.card}`);
      return;
    }
    const chip = ev.target.closest('.filter-chip');
    if (chip) {
      activeFilter = chip.dataset.filter;
      renderChapters();
      return;
    }
    if (ev.target.closest('#clear-filter')) {
      activeFilter = 'all'; activeQuery = '';
      $('#chapter-search').value = '';
      renderChapters();
      $('#chapter-search').focus();
    }
  });

  $('#chapter-search').addEventListener('input', (ev) => {
    activeQuery = ev.target.value;
    renderChapters();
  });

  function openFromLocation() {
    const id = decodeURIComponent(location.hash.replace(/^#/, ''));
    const match = cardMap.get(id);
    if (match) {
      if (!id.startsWith('life-') && $('#chapter-grid').querySelector(`[data-card="${id}"]`)?.classList.contains('is-hidden')) {
        activeFilter = 'all'; activeQuery = ''; $('#chapter-search').value = ''; renderChapters();
      }
      openCard(id, document.querySelector(`[data-card="${id}"]`));
      document.getElementById(id.startsWith('life-') ? 'life' : 'chapters').scrollIntoView();
    }
  }
  window.addEventListener('hashchange', openFromLocation);

  renderLife();
  renderChapters();
  renderReplies();
  openFromLocation();
})();
