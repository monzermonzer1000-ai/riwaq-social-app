"use client";

import { useMemo, useState } from "react";

type Post = {
  id: number;
  name: string;
  handle: string;
  time: string;
  initials: string;
  color: string;
  text: string;
  likes: number;
  comments: number;
  tag?: string;
  liked?: boolean;
};

const starterPosts: Post[] = [
  {
    id: 1,
    name: "آمنة الطيب",
    handle: "@am.eltayeb",
    time: "قبل ١٢ دقيقة",
    initials: "أط",
    color: "sand",
    text: "أحياناً أبسط الحاجات بتصنع يوم جميل… قعدة رايقة، شاي بالنعناع، وناس بنحبهم. مساء الخير يا أهل الرِواق 🌿",
    likes: 24,
    comments: 8,
    tag: "يوميات",
  },
  {
    id: 2,
    name: "محمد عبدالسلام",
    handle: "@m.abdulsalam",
    time: "قبل ٣٥ دقيقة",
    initials: "مع",
    color: "blue",
    text: "سؤال للنقاش: شنو الحاجة الصغيرة البتتمنى تتغير في حينا أو مدينتنا عشان الحياة تكون أسهل؟ خلونا نسمع أفكار بعض.",
    likes: 17,
    comments: 13,
    tag: "نقاش",
  },
  {
    id: 3,
    name: "سارة النور",
    handle: "@sara.noor",
    time: "قبل ساعة",
    initials: "سن",
    color: "rose",
    text: "القراءة ما شرط تكون ساعات طويلة. عشر صفحات كل يوم ممكن تفتح ليك أبواب ما كنت متخيلها. كتابك الحالي شنو؟",
    likes: 31,
    comments: 5,
    tag: "ثقافة",
  },
];

const navItems = [
  { icon: "⌂", label: "الرئيسية", active: true },
  { icon: "⌕", label: "استكشف" },
  { icon: "♧", label: "المجتمعات" },
  { icon: "♧", label: "الإشعارات", count: "3" },
  { icon: "▤", label: "الرسائل" },
];

export default function Home() {
  const [posts, setPosts] = useState(starterPosts);
  const [draft, setDraft] = useState("");
  const [activeTab, setActiveTab] = useState("لك");
  const [notice, setNotice] = useState("");

  const visiblePosts = useMemo(() => posts, [posts]);

  function publishPost() {
    const text = draft.trim();
    if (!text) return;
    setPosts((current) => [
      {
        id: Date.now(),
        name: "منذر",
        handle: "@monzer",
        time: "الآن",
        initials: "من",
        color: "green",
        text,
        likes: 0,
        comments: 0,
        tag: "منشور جديد",
      },
      ...current,
    ]);
    setDraft("");
    setNotice("تمت إضافة منشورك للمعاينة.");
    window.setTimeout(() => setNotice(""), 2600);
  }

  function toggleLike(id: number) {
    setPosts((current) =>
      current.map((post) =>
        post.id === id
          ? { ...post, liked: !post.liked, likes: post.likes + (post.liked ? -1 : 1) }
          : post
      )
    );
  }

  return (
    <main className="site-shell">
      <header className="mobile-header">
        <a className="brand" href="#" aria-label="رواق">
          <span className="brand-mark">ر</span><span>رِواق</span>
        </a>
        <button className="icon-button" aria-label="الإشعارات">♧<i /></button>
      </header>

      <aside className="sidebar">
        <a className="brand brand-large" href="#">
          <span className="brand-mark">ر</span>
          <span>رِواق<small>مساحة تجمعنا</small></span>
        </a>
        <button className="compose-side" onClick={() => document.getElementById("composer")?.focus()}>
          <span>＋</span> اكتب منشور
        </button>
        <nav className="main-nav" aria-label="التنقل الرئيسي">
          {navItems.map((item) => (
            <button key={item.label} className={item.active ? "nav-link selected" : "nav-link"} onClick={() => setNotice(item.label === "الرئيسية" ? "" : "القسم ده حنفعّلو في المرحلة الجاية.")}>
              <span className="nav-icon">{item.icon}</span>
              <span>{item.label}</span>
              {item.count && <b className="nav-count">{item.count}</b>}
            </button>
          ))}
        </nav>
        <div className="sidebar-bottom">
          <div className="mini-profile"><div className="avatar avatar-green">من</div><div><b>منذر</b><small>@monzer</small></div><span>•••</span></div>
          <p>© 2026 رِواق</p>
        </div>
      </aside>

      <section className="feed-column">
        <div className="feed-heading">
          <div><span className="eyebrow">مساحتك اليومية</span><h1>الرئيسية</h1></div>
          <button className="quiet-button" aria-label="الإعدادات">⚙</button>
        </div>
        <div className="feed-tabs">
          {["لك", "المتابَعون", "الأحدث"].map((tab) => (
            <button key={tab} className={activeTab === tab ? "tab active-tab" : "tab"} onClick={() => setActiveTab(tab)}>{tab}</button>
          ))}
        </div>

        <section className="composer-card">
          <div className="avatar avatar-green">من</div>
          <div className="composer-main">
            <textarea id="composer" value={draft} onChange={(e) => setDraft(e.target.value)} placeholder="شنو الحاصل في بالك؟ شاركنا..." rows={3} maxLength={500} />
            <div className="composer-footer">
              <div className="composer-tools"><button title="إضافة صورة" onClick={() => setNotice("رفع الصور حنضيفه بعد ربط التخزين.")}>▧ <span>صورة</span></button><button title="إضافة موقع" onClick={() => setNotice("إضافة الموقع حتتوفر لاحقاً.")}>⌖ <span>موقع</span></button></div>
              <div className="publish-wrap"><small>{draft.length}/500</small><button className="publish-button" onClick={publishPost} disabled={!draft.trim()}>انشر <span>↗</span></button></div>
            </div>
          </div>
        </section>
        {notice && <div className="notice" role="status">{notice}</div>}

        <div className="feed-label"><span>مساحة الناس</span><span className="live-dot" /> <small>محتوى تجريبي للمعاينة</small></div>
        <div className="posts-list">
          {visiblePosts.map((post) => (
            <article className="post-card" key={post.id}>
              <div className="post-top">
                <div className={`avatar avatar-${post.color}`}>{post.initials}</div>
                <div className="post-author"><b>{post.name}</b><span>{post.handle} <i>·</i> {post.time}</span></div>
                <button className="more-button" aria-label="المزيد">•••</button>
              </div>
              <p className="post-text">{post.text}</p>
              {post.tag && <span className="post-tag">#{post.tag}</span>}
              <div className="post-actions">
                <button onClick={() => toggleLike(post.id)} className={post.liked ? "liked" : ""}><span>{post.liked ? "♥" : "♡"}</span> {post.likes}</button>
                <button onClick={() => setNotice("التعليقات حتكون متاحة بعد ربط قاعدة البيانات.")}><span>▢</span> {post.comments}</button>
                <button onClick={() => setNotice("مشاركة المنشورات حنضيفها قريباً.")}><span>↗</span> مشاركة</button>
                <button className="save-action" onClick={() => setNotice("تم حفظ المنشور في المعاينة.")}><span>♧</span></button>
              </div>
            </article>
          ))}
        </div>
        <footer className="mobile-footer">رِواق — مساحة تجمعنا، وين ما كنت.</footer>
      </section>

      <aside className="right-column">
        <div className="search-box"><span>⌕</span><input placeholder="ابحث في رِواق..." aria-label="ابحث في رواق" /></div>
        <section className="welcome-card">
          <div className="welcome-orbit orbit-one" /><div className="welcome-orbit orbit-two" />
          <span className="welcome-kicker">أهلاً بيك في</span><h2>رِواق</h2>
          <p>مساحة حرة تجمع الناس، الأفكار، والحكايات اليومية.</p>
          <div className="welcome-leaf">ر</div>
        </section>
        <section className="side-card">
          <div className="side-card-heading"><h3>مواضيع متداولة</h3><button onClick={() => setNotice("استكشاف المواضيع حيتفعّل قريباً.")}>عرض الكل</button></div>
          {[["#السودان", "٢٫٤ ألف منشور"], ["#صباح_الخير", "١٫٢ ألف منشور"], ["#كتب_وقراءة", "٨٦٠ منشور"], ["#أفكار_بسيطة", "٤٣٠ منشور"]].map(([tag, count]) => <button className="trend-row" key={tag} onClick={() => setNotice(`عرض منشورات ${tag} قريباً.`)}><b>{tag}</b><small>{count}</small></button>)}
        </section>
        <section className="side-card community-card">
          <span className="community-icon">✳</span><div><b>الرِواق لسه في بدايتو</b><p>خلّيك قريب، مساحتنا حتكبر بيكم.</p></div>
        </section>
        <div className="legal-links"><span>عن رِواق</span><span>الخصوصية</span><span>الشروط</span></div>
      </aside>
    </main>
  );
}