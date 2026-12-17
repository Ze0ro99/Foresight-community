"use client";

import { useState } from "react";
import {
  Activity, ArrowRight, BadgeCheck, Bell, BookOpen, CheckCircle2,
  ChevronRight, CircleHelp, Globe2, Hash, LockKeyhole, MessageCircle,
  MessageSquare, Search, ShieldCheck, Users, X
} from "lucide-react";
import { PORTAL } from "@/lib/portal-contract.mjs";

type Locale = "en" | "ar";
type View = "rooms" | "guidelines";
type Room = {
  id: string;
  title: string;
  titleAr: string;
  category: string;
  categoryAr: string;
  description: string;
  descriptionAr: string;
  access: "Public" | "Invite only";
  members: number;
  messages: Array<{
    author: string;
    role: string;
    roleAr: string;
    time: string;
    body: string;
    bodyAr: string;
    initials: string;
  }>;
};

const rooms: Room[] = [
  {
    id: "global-watch",
    title: "Global Watch",
    titleAr: "مراقبة العالم",
    category: "Research",
    categoryAr: "أبحاث",
    description: "Discuss sourced events, trends and uncertainty.",
    descriptionAr: "مناقشة الأحداث والاتجاهات مع المصادر ودرجة عدم اليقين.",
    access: "Public",
    members: 128,
    messages: [
      { author: "Nora", role: "Research contributor", roleAr: "مساهمة بحثية", time: "09:41", body: "Keep the source link beside every event summary. A forecast should never look like a confirmed report.", bodyAr: "يجب إظهار رابط المصدر بجانب كل ملخص حدث. لا ينبغي أن يبدو التوقع كأنه خبر مؤكد.", initials: "N" },
      { author: "Samir", role: "Analyst", roleAr: "محلل", time: "09:28", body: "I added a confidence note and separated observed facts from the scenario assumptions.", bodyAr: "أضفت ملاحظة للثقة وفصلت الوقائع المرصودة عن افتراضات السيناريو.", initials: "S" },
      { author: "Maya", role: "Community guide", roleAr: "مشرفة المجتمع", time: "09:12", body: "Please keep discussion constructive and cite the original publisher when sharing material.", bodyAr: "يرجى الحفاظ على نقاش بنّاء وذكر الناشر الأصلي عند مشاركة أي مادة.", initials: "M" }
    ]
  },
  {
    id: "security-lab",
    title: "Security Lab",
    titleAr: "مختبر الأمن",
    category: "Security",
    categoryAr: "أمن",
    description: "Review defensive findings and practical mitigations.",
    descriptionAr: "مراجعة النتائج الدفاعية وإجراءات التخفيف العملية.",
    access: "Public",
    members: 46,
    messages: [
      { author: "Yousef", role: "Security researcher", roleAr: "باحث أمني", time: "10:04", body: "Document the affected version and evidence before assigning a severity label.", bodyAr: "وثّق الإصدار المتأثر والأدلة قبل تحديد مستوى الخطورة.", initials: "Y" },
      { author: "Lina", role: "Maintainer", roleAr: "مسؤولة صيانة", time: "09:50", body: "The safest first response is to isolate the affected component and preserve the audit trail.", bodyAr: "الاستجابة الأولى الأكثر أماناً هي عزل المكوّن المتأثر والحفاظ على سجل التدقيق.", initials: "L" }
    ]
  },
  {
    id: "builders-hub",
    title: "Builders Hub",
    titleAr: "مجتمع البنّائين",
    category: "Projects",
    categoryAr: "مشاريع",
    description: "Share implementation notes and collaboration plans.",
    descriptionAr: "مشاركة ملاحظات التنفيذ وخطط التعاون.",
    access: "Invite only",
    members: 72,
    messages: [
      { author: "Adam", role: "Project creator", roleAr: "منشئ مشروع", time: "11:15", body: "A useful handoff includes a branch, commit, test result and the remaining acceptance criteria.", bodyAr: "يتضمن التسليم المفيد الفرع ورقم الالتزام ونتيجة الاختبار ومعايير القبول المتبقية.", initials: "A" },
      { author: "Rami", role: "Contributor", roleAr: "مساهم", time: "10:57", body: "I prefer a small reviewed pull request over a large unverified release.", bodyAr: "أفضل طلب سحب صغيراً خاضعاً للمراجعة على إصدار كبير غير متحقق منه.", initials: "R" }
    ]
  }
];

const copy = {
  en: {
    eyebrow: "COLLABORATION PORTAL",
    title: "Foresight Community",
    subtitle: "A focused space for research, security and builders.",
    demo: "PREVIEW WORKSPACE · DEMO CONTENT",
    demoText: "This screen uses illustrative sample content. No live community account or database is connected.",
    rooms: "Rooms",
    guidelines: "Guidelines",
    browse: "Browse spaces",
    search: "Search rooms",
    searchLabel: "Search community rooms",
    active: "Workspace preview",
    public: "Public",
    invite: "Invite only",
    members: "members",
    about: "About this room",
    participants: "Participants",
    moderation: "Moderation",
    moderationText: "Reports and member sanctions are not active in this preview.",
    source: "Source-aware discussion",
    sourceText: "Separate evidence, interpretation and forecasts.",
    original: "Original messages",
    originalText: "Translation is not active; original text remains the reference.",
    composer: "Write a message…",
    signIn: "Pi identity is not connected",
    composerHint: "Sending is disabled until identity and access controls are integrated.",
    send: "Send",
    report: "Report",
    reportDisabled: "Reporting unavailable in preview",
    noResults: "No rooms match this search.",
    rulesTitle: "Community guidelines",
    rulesSubtitle: "The standards that will govern live collaboration.",
    rule1Title: "Respect people and privacy",
    rule1Text: "Do not publish private identifiers, wallet secrets, personal records or content without permission.",
    rule2Title: "Keep evidence visible",
    rule2Text: "Link to original sources and distinguish verified events from analysis, forecasts and hypotheses.",
    rule3Title: "Use moderation fairly",
    rule3Text: "Reports must remain private. Sanctions need trusted moderator authority and an audit record.",
    rule4Title: "Preserve original content",
    rule4Text: "Translations must remain labelled variants; the original message is not silently replaced.",
    rule5Title: "No financial promises",
    rule5Text: "Reputation, points and revenue shares must come from verified events and reviewed rules.",
    gates: "Activation gates",
    gate1: "Verified Pi identity mapped to Supabase Auth",
    gate2: "Real PostgreSQL RLS tests using Supabase JWTs",
    gate3: "Privacy, moderation, retention and appeal policies",
    gate4: "Pi Browser device acceptance and operational moderators",
    locked: "Not connected",
    sample: "SAMPLE",
    roomStatus: "Room status",
    previewOnly: "Preview only",
    identity: "Identity",
    notSignedIn: "Not signed in",
    notifications: "Notifications",
    notEnabled: "Not enabled",
    noData: "No live data",
    viewStatus: "Live services remain disabled",
    membersTitle: "Community members",
    messageExamples: "Illustrative messages",
    demoMode: "Demo mode",
    online: "Local preview"
  },
  ar: {
    eyebrow: "بوابة التعاون",
    title: "مجتمع Foresight",
    subtitle: "مساحة مركزة للأبحاث والأمن والبنّائين.",
    demo: "مساحة معاينة · محتوى تجريبي",
    demoText: "تستخدم هذه الشاشة محتوى توضيحياً. لا يوجد حساب مجتمع مباشر أو اتصال بقاعدة البيانات.",
    rooms: "الغرف",
    guidelines: "الإرشادات",
    browse: "استكشاف المساحات",
    search: "البحث في الغرف",
    searchLabel: "البحث في غرف المجتمع",
    active: "معاينة مساحة العمل",
    public: "عامة",
    invite: "بدعوة فقط",
    members: "أعضاء",
    about: "حول هذه الغرفة",
    participants: "المشاركون",
    moderation: "الإشراف",
    moderationText: "الإبلاغ وإجراءات العضوية غير مفعّلة في هذه المعاينة.",
    source: "نقاش يستند إلى المصادر",
    sourceText: "افصل بين الأدلة والتفسير والتوقعات.",
    original: "الرسائل الأصلية",
    originalText: "الترجمة غير مفعّلة؛ النص الأصلي هو المرجع.",
    composer: "اكتب رسالة…",
    signIn: "هوية Pi غير متصلة",
    composerHint: "الإرسال معطل حتى دمج الهوية وضوابط الوصول.",
    send: "إرسال",
    report: "إبلاغ",
    reportDisabled: "الإبلاغ غير متاح في المعاينة",
    noResults: "لا توجد غرف تطابق البحث.",
    rulesTitle: "إرشادات المجتمع",
    rulesSubtitle: "المعايير التي ستحكم التعاون المباشر.",
    rule1Title: "احترام الأشخاص والخصوصية",
    rule1Text: "لا تنشر معرفات خاصة أو أسرار المحافظ أو سجلات شخصية أو محتوى دون إذن.",
    rule2Title: "إبقاء الأدلة ظاهرة",
    rule2Text: "اربط المصادر الأصلية وميّز الأحداث المؤكدة عن التحليل والتوقعات والفرضيات.",
    rule3Title: "استخدام الإشراف بعدالة",
    rule3Text: "يجب أن تبقى البلاغات خاصة. وتتطلب العقوبات صلاحية مشرف موثوقة وسجل تدقيق.",
    rule4Title: "الحفاظ على المحتوى الأصلي",
    rule4Text: "يجب أن تبقى الترجمات نسخاً موسومة؛ ولا يُستبدل النص الأصلي بصمت.",
    rule5Title: "لا وعود مالية",
    rule5Text: "يجب أن تستند السمعة والنقاط وتقسيم الإيرادات إلى أحداث موثقة وقواعد مراجعة.",
    gates: "بوابات التفعيل",
    gate1: "ربط هوية Pi موثقة بمصادقة Supabase",
    gate2: "اختبارات PostgreSQL RLS حقيقية باستخدام رموز Supabase",
    gate3: "سياسات الخصوصية والإشراف والاحتفاظ والاستئناف",
    gate4: "اختبار Pi Browser ووجود مشرفين تشغيليين",
    locked: "غير متصل",
    sample: "مثال",
    roomStatus: "حالة الغرفة",
    previewOnly: "معاينة فقط",
    identity: "الهوية",
    notSignedIn: "لم يتم تسجيل الدخول",
    notifications: "الإشعارات",
    notEnabled: "غير مفعّلة",
    noData: "لا توجد بيانات مباشرة",
    viewStatus: "الخدمات المباشرة لا تزال معطلة",
    membersTitle: "أعضاء المجتمع",
    messageExamples: "رسائل توضيحية",
    demoMode: "الوضع التجريبي",
    online: "معاينة محلية"
  }
};

export default function CommunityWorkspace() {
  const [locale, setLocale] = useState<Locale>("en");
  const [view, setView] = useState<View>("rooms");
  const [query, setQuery] = useState("");
  const [activeRoomId, setActiveRoomId] = useState(rooms[0].id);
  const t = copy[locale];
  const isArabic = locale === "ar";
  const activeRoom = rooms.find(room => room.id === activeRoomId) ?? rooms[0];
  const filteredRooms = rooms.filter(room => {
    const text = [room.title, room.titleAr, room.category, room.categoryAr].join(" ").toLowerCase();
    return text.includes(query.trim().toLowerCase());
  });

  return (
    <main className="community-shell" lang={locale} dir={isArabic ? "rtl" : "ltr"}>
      <header className="community-topbar">
        <a className="community-brand" href="/" aria-label={t.title}>
          <span className="community-logo"><MessageSquare size={21} /></span>
          <span><strong>FORESIGHT PATHS</strong><small>{t.eyebrow}</small></span>
        </a>
        <div className="community-top-actions">
          <span className="community-local-status"><span />{t.online}</span>
          <button className="community-locale" type="button" onClick={() => setLocale(isArabic ? "en" : "ar")} aria-label={isArabic ? "Switch to English" : "التبديل إلى العربية"}>
            <Globe2 size={15} />{isArabic ? "English" : "العربية"}
          </button>
        </div>
      </header>

      <section className="community-hero">
        <div>
          <span className="community-eyebrow"><Users size={14} />{t.eyebrow}</span>
          <h1>{t.title}</h1>
          <p>{t.subtitle}</p>
        </div>
        <div className="community-hero-mark" aria-hidden="true"><MessageCircle size={50} /><span>01</span></div>
      </section>

      <div className="community-demo-banner" role="note">
        <div className="community-demo-icon"><Activity size={17} /></div>
        <div><strong>{t.demo}</strong><p>{t.demoText}</p></div>
        <span className="community-demo-tag">{t.sample}</span>
      </div>

      <div className="community-layout">
        <aside className="community-sidebar">
          <div className="community-sidebar-heading"><span>{t.browse}</span><span className="community-count">{rooms.length.toString().padStart(2, "0")}</span></div>
          <nav className="community-nav" aria-label={t.browse}>
            <button type="button" className={view === "rooms" ? "active" : ""} onClick={() => setView("rooms")} aria-pressed={view === "rooms"}><Hash size={16} />{t.rooms}<ChevronRight size={15} /></button>
            <button type="button" className={view === "guidelines" ? "active" : ""} onClick={() => setView("guidelines")} aria-pressed={view === "guidelines"}><BookOpen size={16} />{t.guidelines}<ChevronRight size={15} /></button>
          </nav>
          <div className="community-search">
            <Search size={15} />
            <input value={query} onChange={event => setQuery(event.target.value)} placeholder={t.search} aria-label={t.searchLabel} />
            {query && <button type="button" onClick={() => setQuery("")} aria-label={isArabic ? "مسح البحث" : "Clear search"}><X size={14} /></button>}
          </div>
          <div className="community-room-list">
            {filteredRooms.map(room => (
              <button key={room.id} type="button" className={"community-room-choice " + (view === "rooms" && activeRoomId === room.id ? "selected" : "")} onClick={() => { setActiveRoomId(room.id); setView("rooms"); }}>
                <span className="community-room-symbol"><Hash size={16} /></span>
                <span className="community-room-choice-copy"><strong>{isArabic ? room.titleAr : room.title}</strong><small>{isArabic ? room.categoryAr : room.category}</small></span>
                <span className="community-room-members">{room.members}</span>
              </button>
            ))}
            {!filteredRooms.length && <p className="community-no-results">{t.noResults}</p>}
          </div>
          <div className="community-sidebar-footer"><ShieldCheck size={16} /><span>{t.moderation}<small>{t.previewOnly}</small></span></div>
        </aside>

        <section className="community-main-panel">
          {view === "rooms" ? (
            <>
              <div className="community-panel-heading">
                <div className="community-room-title"><span className="community-room-title-icon"><Hash size={18} /></span><div><h2>{isArabic ? activeRoom.titleAr : activeRoom.title}</h2><small>{isArabic ? activeRoom.descriptionAr : activeRoom.description}</small></div></div>
                <span className="community-preview-chip"><span />{t.active}</span>
              </div>
              <div className="community-room-meta">
                <span><Users size={14} />{activeRoom.members} {t.members}</span>
                <span><LockKeyhole size={14} />{activeRoom.access === "Public" ? t.public : t.invite}</span>
                <span><BadgeCheck size={14} />{t.demoMode}</span>
              </div>
              <div className="community-message-heading"><span>{t.messageExamples}</span><span>{t.sample}</span></div>
              <div className="community-messages" aria-live="polite">
                {activeRoom.messages.map((message, index) => (
                  <article className="community-message" key={activeRoom.id + "-" + index}>
                    <span className={"community-avatar avatar-" + index}>{message.initials}</span>
                    <div className="community-message-content">
                      <div className="community-message-author"><strong>{message.author}</strong><span>{isArabic ? message.roleAr : message.role}</span><time>{message.time}</time></div>
                      <p>{isArabic ? message.bodyAr : message.body}</p>
                    </div>
                  </article>
                ))}
              </div>
              <div className="community-composer">
                <div className="community-composer-input"><MessageCircle size={17} /><span>{t.composer}</span><LockKeyhole size={14} /></div>
                <button type="button" disabled aria-label={t.signIn}><ArrowRight size={17} />{t.send}</button>
                <p><LockKeyhole size={13} />{t.composerHint}</p>
              </div>
            </>
          ) : (
            <div className="community-guidelines">
              <span className="community-eyebrow"><BookOpen size={14} />{t.guidelines}</span>
              <h2>{t.rulesTitle}</h2>
              <p className="community-guidelines-lead">{t.rulesSubtitle}</p>
              <div className="community-rules-grid">
                {[
                  [t.rule1Title, t.rule1Text],
                  [t.rule2Title, t.rule2Text],
                  [t.rule3Title, t.rule3Text],
                  [t.rule4Title, t.rule4Text],
                  [t.rule5Title, t.rule5Text]
                ].map(([title, text], index) => (
                  <article className="community-rule" key={title}><span>0{index + 1}</span><div><strong>{title}</strong><p>{text}</p></div></article>
                ))}
              </div>
            </div>
          )}
        </section>

        <aside className="community-context-panel">
          <div className="community-context-heading"><span>{t.about}</span><CircleHelp size={16} /></div>
          <div className="community-context-card"><span className="community-context-icon"><ShieldCheck size={17} /></span><strong>{t.moderation}</strong><p>{t.moderationText}</p><small>{t.reportDisabled}</small></div>
          <div className="community-context-card"><span className="community-context-icon violet"><Activity size={17} /></span><strong>{t.source}</strong><p>{t.sourceText}</p></div>
          <div className="community-context-card"><span className="community-context-icon gold"><MessageSquare size={17} /></span><strong>{t.original}</strong><p>{t.originalText}</p></div>
          <div className="community-activation">
            <strong>{t.gates}</strong>
            <ul>
              <li><CheckCircle2 size={14} />{t.gate1}</li>
              <li><CheckCircle2 size={14} />{t.gate2}</li>
              <li><CheckCircle2 size={14} />{t.gate3}</li>
              <li><CheckCircle2 size={14} />{t.gate4}</li>
            </ul>
          </div>
          <div className="community-identity-status"><span><Bell size={15} />{t.notifications}</span><strong>{t.notEnabled}</strong></div>
        </aside>
      </div>

      <footer className="community-footer"><span>FORESIGHT PATHS · {PORTAL.id.toUpperCase()}</span><span>{t.viewStatus}</span></footer>
    </main>
  );
}
