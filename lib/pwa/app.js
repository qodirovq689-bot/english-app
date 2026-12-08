(() => {
  'use strict';

  const LEVELS = ['A1', 'A2', 'B1', 'B2', 'C1'];
  const state = {
    tab: 'home',
    stack: [],
    overview: null,
    activeLevel: 'A1',
    activeUnitId: null,
    activeLesson: null,
    lessonSubTab: 'vocab',
    vocabQuery: '',
    vocabLevel: '',
    vocabDueOnly: false,
    vocabItems: [],
    vocabTotal: 0,
    assessments: null,
    activeAssessment: null,
    assessmentAnswers: {},
    assessmentResult: null,
    exState: { mc: {}, fb: {}, sb: {}, tr: {}, graded: false, score: 0 },
    listenAnswers: {},
    roleplayIdx: 0,
    roleplayTurns: [],
  };

  const mainEl = document.getElementById('main-content');
  const titleEl = document.getElementById('nav-title');
  const backBtn = document.getElementById('nav-back-btn');
  const rightEl = document.getElementById('nav-right');
  const toastEl = document.getElementById('toast');

  function esc(str) {
    return String(str ?? '')
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;')
      .replace(/'/g, '&#39;');
  }

  function normText(str) {
    return String(str ?? '')
      .toLowerCase()
      .replace(/[.?,!'"’]/g, '')
      .replace(/\s+/g, ' ')
      .trim();
  }

  function showToast(msg) {
    toastEl.textContent = msg;
    toastEl.classList.remove('hidden');
    clearTimeout(showToast._timer);
    showToast._timer = setTimeout(() => toastEl.classList.add('hidden'), 2600);
  }

  async function apiGet(url) {
    const res = await fetch(url);
    if (!res.ok) throw new Error(`HTTP ${res.status}`);
    return res.json();
  }

  async function apiPost(url, payload) {
    const res = await fetch(url, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(payload),
    });
    if (!res.ok) throw new Error(`HTTP ${res.status}`);
    return res.json();
  }

  function speakWord(text) {
    if (!('speechSynthesis' in window)) {
      showToast('Ovozli talaffuz brauzerda qo‘llab-quvvatlanmadi');
      return;
    }
    window.speechSynthesis.cancel();
    const u = new SpeechSynthesisUtterance(text);
    u.lang = 'en-GB';
    u.rate = 0.92;
    window.speechSynthesis.speak(u);
  }

  function setNavbar(title, showBack = false, rightText = '') {
    titleEl.textContent = title;
    backBtn.classList.toggle('hidden', !showBack);
    rightEl.textContent = rightText;
  }

  function updateTabBar() {
    document.querySelectorAll('.tab-btn').forEach((btn) => {
      btn.classList.toggle('active', btn.dataset.tab === state.tab);
    });
  }

  function pushView(viewFn) {
    state.stack.push(viewFn);
  }

  backBtn.addEventListener('click', () => {
    if (state.stack.length > 1) {
      state.stack.pop();
      const prev = state.stack[state.stack.length - 1];
      prev();
    } else {
      state.stack = [];
      renderCurrentTab();
    }
  });

  document.querySelectorAll('.tab-btn').forEach((btn) => {
    btn.addEventListener('click', () => {
      state.tab = btn.dataset.tab;
      state.stack = [];
      updateTabBar();
      renderCurrentTab();
    });
  });

  async function renderCurrentTab() {
    if (state.tab === 'home') return renderHome();
    if (state.tab === 'lessons') return renderLevelsOrUnits();
    if (state.tab === 'vocab') return renderVocabulary();
    if (state.tab === 'tests') return renderAssessments();
    if (state.tab === 'profile') return renderProfile();
  }

  function isIosSafariBrowser() {
    const ua = navigator.userAgent || '';
    const isIos = /iPhone|iPad|iPod/i.test(ua);
    const isStandalone = window.navigator.standalone === true || window.matchMedia('(display-mode: standalone)').matches;
    return isIos && !isStandalone;
  }

  async function renderHome() {
    setNavbar('EngUz A1–C1', false, '');
    mainEl.innerHTML = '<div class="loading-box">Ma’lumotlar yuklanmoqda...</div>';
    try {
      const ov = await apiGet('/api/overview');
      state.overview = ov;
      state.activeLevel = ov.profile.current_level || 'A1';
      const p = ov.profile;
      const totalDone = ov.levels.reduce((acc, l) => acc + (l.completed_lessons || 0), 0);

      const installBanner = isIosSafariBrowser()
        ? `<div class="card callout">
             <strong>iPhone ekraniga o‘rnatish:</strong> Safari pastidagi <strong>Ulashish (Share)</strong> tugmasini bosing va <strong>"Add to Home Screen"</strong> ni tanlang — ilova to‘liq ekran rejimida ochiladi.
           </div>`
        : '';

      const resumeCard = ov.last_lesson
        ? `<div class="card">
             <div class="row">
               <div>
                 <div class="muted">Oxirgi o‘qilgan dars</div>
                 <strong>${esc(ov.last_lesson.title_en)}</strong>
                 <div class="muted">${esc(ov.last_lesson.title_uz)}</div>
               </div>
               <button class="btn btn-primary btn-sm" id="btn-resume-lesson">Davom etish</button>
             </div>
           </div>`
        : '';

      const levelCards = ov.levels
        .map((lv) => {
          const pct = Math.round(((lv.completed_lessons || 0) / lv.planned_lessons) * 100);
          return `<button class="list-item level-jump" data-level="${esc(lv.level_code)}">
            <div class="row" style="justify-content:flex-start;">
              <img src="/assets/images/badge_${esc(lv.level_code)}.png" alt="${esc(lv.level_code)}" width="42" height="42" style="border-radius:10px;" />
              <div>
                <strong>${esc(lv.level_code)} — ${esc(lv.name_en)}</strong>
                <div class="muted">${esc(lv.name_uz)} • ${lv.completed_lessons || 0}/${lv.planned_lessons} dars</div>
              </div>
            </div>
            <span class="badge">${pct}%</span>
          </button>`;
        })
        .join('');

      mainEl.innerHTML = `
        <div class="card hero-card">
          <div class="row">
            <div>
              <div class="muted">Xush kelibsiz,</div>
              <h2 style="margin:2px 0 4px;">${esc(p.first_name)}</h2>
              <span class="badge" style="background:rgba(255,255,255,0.22);color:#fff;">Joriy daraja: ${esc(p.current_level)}</span>
            </div>
            <img src="/assets/icons/apple-touch-icon.png" alt="Logo" width="54" height="54" style="border-radius:14px;" />
          </div>
          <div class="stats-grid">
            <div class="stat-box">
              <div class="stat-val">${totalDone}/${ov.totals.lessons}</div>
              <div class="stat-lbl">Darslar</div>
            </div>
            <div class="stat-box">
              <div class="stat-val">${p.total_xp} XP</div>
              <div class="stat-lbl">Ball</div>
            </div>
            <div class="stat-box">
              <div class="stat-val">${ov.due_vocab_count}</div>
              <div class="stat-lbl">Takrorlash</div>
            </div>
          </div>
        </div>
        ${installBanner}
        ${resumeCard}
        <div class="card">
          <div class="row">
            <div>
              <strong>Darajani aniqlash testi</strong>
              <div class="muted">A1–C1 oralig‘ida sizga mos darajani toping</div>
            </div>
            <button class="btn btn-soft btn-sm" id="btn-go-placement">Boshlash</button>
          </div>
        </div>
        <h3 style="margin:12px 4px 8px;font-size:16px;">CEFR Darajalari (A1–C1)</h3>
        ${levelCards}
      `;

      document.getElementById('btn-go-placement')?.addEventListener('click', () => openAssessment('PLACEMENT'));
      document.getElementById('btn-resume-lesson')?.addEventListener('click', () => openLesson(ov.last_lesson.lesson_id));
      mainEl.querySelectorAll('.level-jump').forEach((el) => {
        el.addEventListener('click', () => {
          state.activeLevel = el.dataset.level;
          state.tab = 'lessons';
          state.stack = [];
          updateTabBar();
          renderLevelsOrUnits();
        });
      });
    } catch (err) {
      mainEl.innerHTML = `<div class="card">Xatolik yuz berdi: ${esc(err.message)}</div>`;
    }
  }

  async function renderLevelsOrUnits() {
    state.stack = [() => renderLevelsOrUnits()];
    setNavbar(`${state.activeLevel} Bo‘limlar`, false, '');
    mainEl.innerHTML = '<div class="loading-box">Bo‘limlar yuklanmoqda...</div>';

    try {
      const data = await apiGet(`/api/levels/${state.activeLevel}/units`);
      const pills = LEVELS.map(
        (lv) => `<button class="pill ${lv === state.activeLevel ? 'active' : ''}" data-lv="${lv}">${lv}</button>`
      ).join('');

      const listHtml = data.units
        .map((u) => {
          const done = u.user_completed_lessons || 0;
          const pct = Math.round((done / u.planned_lessons) * 100);
          return `<button class="list-item unit-btn" data-uid="${esc(u.unit_id)}">
            <div style="flex:1;min-width:0;">
              <div class="row">
                <strong>${u.unit_number}. ${esc(u.title_en)}</strong>
                <span class="badge ${done >= u.planned_lessons ? 'green' : ''}">${done}/${u.planned_lessons}</span>
              </div>
              <div class="muted">${esc(u.title_uz)} • ${esc(u.grammar_focus)}</div>
              <div class="progress-track"><div class="progress-fill" style="width:${pct}%"></div></div>
            </div>
          </button>`;
        })
        .join('');

      mainEl.innerHTML = `<div class="pill-bar">${pills}</div>${listHtml}`;
      mainEl.querySelectorAll('.pill').forEach((b) =>
        b.addEventListener('click', () => {
          state.activeLevel = b.dataset.lv;
          renderLevelsOrUnits();
        })
      );
      mainEl.querySelectorAll('.unit-btn').forEach((b) =>
        b.addEventListener('click', () => openUnit(b.dataset.uid))
      );
    } catch (err) {
      mainEl.innerHTML = `<div class="card">Bo‘limlarni yuklab bo‘lmadi: ${esc(err.message)}</div>`;
    }
  }

  async function cacheUnitOffline(unitId, btn) {
    try {
      btn.disabled = true;
      btn.textContent = 'Yuklanmoqda...';
      const bundle = await apiGet(`/api/units/${unitId}/bundle`);
      if ('caches' in window) {
        const cache = await caches.open('enguz-a1c1-v1');
        const urls = [];
        for (const l of bundle.lessons) {
          urls.push(`/api/lessons/${l.lesson_id}`);
          if (l.audio_urls?.dialogue) urls.push(l.audio_urls.dialogue);
          if (l.audio_urls?.reading) urls.push(l.audio_urls.reading);
        }
        await Promise.all(
          urls.map(async (u) => {
            const resp = await fetch(u);
            if (resp.ok) await cache.put(u, resp);
          })
        );
      }
      const cachedUnits = JSON.parse(localStorage.getItem('offline_units') || '[]');
      if (!cachedUnits.includes(unitId)) cachedUnits.push(unitId);
      localStorage.setItem('offline_units', JSON.stringify(cachedUnits));
      btn.textContent = 'Offline saqlandi ✓';
      showToast(`${unitId} offline saqlandi`);
    } catch (e) {
      btn.disabled = false;
      btn.textContent = 'Offline saqlash';
      showToast('Offline saqlashda xatolik');
    }
  }

  async function openUnit(unitId) {
    state.activeUnitId = unitId;
    pushView(() => openUnit(unitId));
    setNavbar(unitId, true, '');
    mainEl.innerHTML = '<div class="loading-box">Darslar yuklanmoqda...</div>';

    try {
      const data = await apiGet(`/api/units/${unitId}/lessons`);
      const u = data.unit;
      setNavbar(`${u.level_code} • ${u.unit_number}-bo‘lim`, true, '');
      const cachedUnits = JSON.parse(localStorage.getItem('offline_units') || '[]');
      const isCached = cachedUnits.includes(unitId);

      const lessonsHtml = data.lessons
        .map((l) => {
          const isDone = l.status === 'completed';
          const badge = isDone
            ? `<span class="badge green">${Math.round(l.exercise_score_percent)}% ✓</span>`
            : `<span class="badge">${l.duration_minutes} daq</span>`;
          return `<button class="list-item lesson-btn" data-lid="${esc(l.lesson_id)}">
            <div>
              <strong>${l.lesson_number}. ${esc(l.title_en)}</strong>
              <div class="muted">${esc(l.title_uz)}</div>
            </div>
            ${badge}
          </button>`;
        })
        .join('');

      const quizCard = data.quiz
        ? `<div class="card">
             <div class="row">
               <div>
                 <strong>Bo‘lim nazorat testi</strong>
                 <div class="muted">${data.quiz.duration_minutes} daq • O‘tish bali: ${data.quiz.pass_percent}%</div>
               </div>
               <button class="btn btn-primary btn-sm" id="btn-unit-quiz">Testni yechish</button>
             </div>
           </div>`
        : '';

      mainEl.innerHTML = `
        <div class="card">
          <div class="row">
            <div>
              <h2 style="margin:0 0 4px;font-size:19px;">${esc(u.title_en)}</h2>
              <div class="muted">${esc(u.title_uz)}</div>
              <div style="margin-top:6px;"><span class="badge">${esc(u.grammar_focus)}</span></div>
            </div>
            <button class="btn btn-soft btn-sm" id="btn-offline-unit">${isCached ? 'Offline saqlandi ✓' : 'Offline saqlash'}</button>
          </div>
        </div>
        ${lessonsHtml}
        ${quizCard}
      `;

      document.getElementById('btn-offline-unit')?.addEventListener('click', (e) => cacheUnitOffline(unitId, e.currentTarget));
      document.getElementById('btn-unit-quiz')?.addEventListener('click', () => openAssessment(data.quiz.assessment_id));
      mainEl.querySelectorAll('.lesson-btn').forEach((b) =>
        b.addEventListener('click', () => openLesson(b.dataset.lid))
      );
    } catch (err) {
      mainEl.innerHTML = `<div class="card">Darslarni yuklab bo‘lmadi: ${esc(err.message)}</div>`;
    }
  }

  async function openLesson(lessonId) {
    pushView(() => openLesson(lessonId));
    setNavbar(lessonId, true, '');
    mainEl.innerHTML = '<div class="loading-box">Dars yuklanmoqda...</div>';

    try {
      const lesson = await apiGet(`/api/lessons/${lessonId}`);
      state.activeLesson = lesson;
      state.lessonSubTab = 'vocab';
      state.exState = { mc: {}, fb: {}, sb: {}, tr: {}, graded: false, score: 0 };
      state.listenAnswers = {};
      state.roleplayIdx = 0;
      state.roleplayTurns = [];
      renderLessonView();
    } catch (err) {
      mainEl.innerHTML = `<div class="card">Dars topilmadi: ${esc(err.message)}</div>`;
    }
  }

  function renderLessonView() {
    const l = state.activeLesson;
    setNavbar(`${l.level_code} • ${l.lesson_number}-dars`, true, l.progress.status === 'completed' ? 'Bajarildi ✓' : '');

    const subTabs = [
      ['vocab', 'So‘zlar'],
      ['dialogue', 'Dialog'],
      ['grammar', 'Grammatika'],
      ['reading', 'O‘qish & Yozish'],
      ['exercises', 'Mashqlar'],
      ['roleplay', 'AI Suhbat'],
    ];

    const pills = subTabs
      .map(([k, label]) => `<button class="pill ${state.lessonSubTab === k ? 'active' : ''}" data-sub="${k}">${label}</button>`)
      .join('');

    let bodyHtml = '';
    if (state.lessonSubTab === 'vocab') bodyHtml = renderLessonVocab(l);
    if (state.lessonSubTab === 'dialogue') bodyHtml = renderLessonDialogue(l);
    if (state.lessonSubTab === 'grammar') bodyHtml = renderLessonGrammar(l);
    if (state.lessonSubTab === 'reading') bodyHtml = renderLessonReadingWriting(l);
    if (state.lessonSubTab === 'exercises') bodyHtml = renderLessonExercises(l);
    if (state.lessonSubTab === 'roleplay') bodyHtml = renderLessonRoleplay(l);

    mainEl.innerHTML = `
      <div class="card">
        <div class="row">
          <span class="badge">${esc(l.topic)}</span>
          <span class="muted">${l.duration_minutes} daq</span>
        </div>
        <h2 style="margin:6px 0 3px;font-size:19px;">${esc(l.title_en)}</h2>
        <div class="muted">${esc(l.title_uz)}</div>
        <div style="margin-top:8px;font-size:14px;"><strong>Maqsad:</strong> ${esc(l.communication_outcome)}</div>
      </div>
      <div class="pill-bar">${pills}</div>
      <div id="lesson-body">${bodyHtml}</div>
    `;

    mainEl.querySelectorAll('[data-sub]').forEach((b) =>
      b.addEventListener('click', () => {
        state.lessonSubTab = b.dataset.sub;
        renderLessonView();
      })
    );

    wireLessonBodyEvents(l);
  }

  function renderLessonVocab(l) {
    const cards = l.vocabulary
      .map(
        (v) => `
      <div class="flashcard vocab-card" data-vid="${esc(v.vocab_id)}">
        <div class="row">
          <span class="badge">${esc(v.part_of_speech)}</span>
          <button class="btn btn-soft btn-sm speak-btn" type="button" data-word="${esc(v.en)}">&#128266; Eshitish</button>
        </div>
        <div class="flashcard-word" style="margin-top:8px;">${esc(v.en)}</div>
        <div class="ipa">${esc(v.ipa)} • [${esc(v.pronunciation_uz)}]</div>
        <div class="vocab-back hidden" style="margin-top:10px;border-top:1px solid var(--border);padding-top:10px;text-align:left;">
          <div><strong>Tarjima:</strong> ${esc(v.uz)}</div>
          <div style="margin-top:4px;"><strong>Misol:</strong> ${esc(v.example_en)}</div>
          <div class="muted">${esc(v.example_uz)}</div>
          ${v.collocations ? `<div class="muted" style="margin-top:4px;"><strong>Birikma:</strong> ${esc(v.collocations)}</div>` : ''}
          <div class="row" style="margin-top:10px;">
            <button class="btn btn-outline btn-sm srs-btn" type="button" data-vid="${esc(v.vocab_id)}" data-ok="0">Takrorlash</button>
            <button class="btn btn-green btn-sm srs-btn" type="button" data-vid="${esc(v.vocab_id)}" data-ok="1">Bilaman ✓</button>
          </div>
        </div>
        <div class="muted tap-hint" style="margin-top:8px;font-size:12px;">Tarjimani ko‘rish uchun bosing</div>
      </div>`
      )
      .join('');
    return cards;
  }

  function renderLessonDialogue(l) {
    const audioUrl = l.audio_urls?.dialogue || '';
    const speakers = l.dialogue?.speakers?.map((s) => s.name) || [];
    const linesHtml = (l.dialogue?.lines || [])
      .map((ln, idx) => {
        const isRight = speakers[1] && ln.speaker === speakers[1];
        return `<div class="bubble ${isRight ? 'right' : 'left'}">
          <div style="font-size:12px;font-weight:700;color:var(--primary);">${esc(ln.speaker)}</div>
          <div>${esc(ln.en)}</div>
          <div class="muted uz-line">${esc(ln.uz)}</div>
        </div>`;
      })
      .join('');

    const listenQs = (l.listening?.questions || [])
      .map((q, qi) => {
        const picked = state.listenAnswers[qi];
        const opts = q.options
          .map((op, oi) => {
            let cls = 'option-btn listen-opt';
            if (picked !== undefined) {
              if (oi === q.correct_index) cls += ' correct';
              else if (oi === picked) cls += ' wrong';
            }
            return `<button class="${cls}" data-qi="${qi}" data-oi="${oi}" type="button">${esc(op)}</button>`;
          })
          .join('');
        const exp = picked !== undefined ? `<div class="muted" style="margin-top:4px;">${esc(q.explanation_uz)}</div>` : '';
        return `<div class="card"><strong>${qi + 1}. ${esc(q.q)}</strong><div style="margin-top:8px;">${opts}</div>${exp}</div>`;
      })
      .join('');

    return `
      <div class="audio-box">
        <div class="row" style="margin-bottom:6px;">
          <strong>Dialog audiosi (${esc(l.listening?.accent || 'English')})</strong>
          <div style="display:flex;gap:4px;">
            <button class="btn btn-outline btn-sm rate-btn" data-rate="0.75">0.75x</button>
            <button class="btn btn-outline btn-sm rate-btn" data-rate="1">1x</button>
            <button class="btn btn-outline btn-sm rate-btn" data-rate="1.25">1.25x</button>
          </div>
        </div>
        ${audioUrl ? `<audio id="lesson-audio" controls preload="metadata" src="${esc(audioUrl)}"></audio>` : '<div class="muted">Audio topilmadi</div>'}
      </div>
      <div class="card">
        <div class="row" style="margin-bottom:10px;">
          <strong>${esc(l.dialogue?.setting || 'Dialog')}</strong>
          <button class="btn btn-soft btn-sm" id="toggle-uz-dialogue">Tarjima: Ko‘rsatish/Yashirish</button>
        </div>
        ${linesHtml}
      </div>
      <h3 style="margin:10px 4px;font-size:16px;">Tinglab tushunish savollari</h3>
      ${listenQs}
    `;
  }

  function renderLessonGrammar(l) {
    return l.grammar
      .map((g) => {
        const formsHtml = Object.entries(g.forms || {})
          .map(([k, v]) => `<div><strong>${esc(k)}:</strong> ${esc(v)}</div>`)
          .join('');
        const exHtml = (g.examples || [])
          .map((e) => `<div style="margin-bottom:6px;"><strong>${esc(e.en)}</strong><div class="muted">${esc(e.uz)}</div></div>`)
          .join('');
        const misHtml = (g.common_mistakes_uz_learners || [])
          .map(
            (m) => `<div class="callout">
              <div style="color:var(--red);">✗ ${esc(m.incorrect)}</div>
              <div style="color:var(--green);font-weight:600;">✓ ${esc(m.correct)}</div>
              <div class="muted" style="margin-top:3px;">${esc(m.note_uz)}</div>
            </div>`
          )
          .join('');
        const pracHtml = (g.practice || [])
          .map(
            (p, idx) => `<div style="margin-top:8px;">
              <div>${idx + 1}. ${esc(p.prompt)}</div>
              <button class="btn btn-soft btn-sm reveal-ans-btn" data-ans="${esc(p.answer)}" style="margin-top:4px;">Javobni ko‘rish</button>
            </div>`
          )
          .join('');

        return `
          <div class="card">
            <h3 style="margin:0 0 6px;color:var(--primary);">${esc(g.pattern)}</h3>
            <p style="margin:0 0 10px;">${esc(g.explanation_uz)}</p>
            <div class="card" style="background:#F8FAFC;box-shadow:none;">${formsHtml}</div>
            <h4 style="margin:8px 0 6px;">Misollar</h4>
            ${exHtml}
            <h4 style="margin:10px 0 6px;">O‘zbek o‘quvchilar ko‘p qiladigan xatolar</h4>
            ${misHtml}
            ${pracHtml ? `<h4 style="margin:10px 0 6px;">Mashq</h4>${pracHtml}` : ''}
          </div>
        `;
      })
      .join('');
  }

  function renderLessonReadingWriting(l) {
    const r = l.reading || {};
    const w = l.writing || {};
    const s = l.speaking || {};
    const audioUrl = l.audio_urls?.reading || '';
    const rQs = [...(r.main_idea_questions || []), ...(r.specific_information_questions || []), ...(r.inference_questions || [])]
      .map(
        (q, i) => `<div style="margin-top:8px;">
          <div><strong>${i + 1}. ${esc(q.q)}</strong></div>
          <button class="btn btn-soft btn-sm reveal-ans-btn" data-ans="${esc(q.answer)}" style="margin-top:4px;">Javobni ko‘rish</button>
        </div>`
      )
      .join('');

    const repeatList = (s.repeat_after_me || [])
      .map(
        (txt) => `<div class="row" style="padding:6px 0;border-bottom:1px solid var(--border);">
          <span>${esc(txt)}</span>
          <button class="btn btn-soft btn-sm speak-btn" data-word="${esc(txt)}">&#128266;</button>
        </div>`
      )
      .join('');

    return `
      <div class="audio-box">
        <strong>O‘qish matni audiosi</strong>
        ${audioUrl ? `<audio id="lesson-audio" controls preload="metadata" src="${esc(audioUrl)}" style="margin-top:6px;"></audio>` : ''}
      </div>
      <div class="card">
        <div class="row">
          <h3 style="margin:0;">${esc(r.title || 'Reading')}</h3>
          <button class="btn btn-soft btn-sm" id="toggle-reading-uz">O‘zbekcha</button>
        </div>
        <p style="margin-top:10px;">${esc(r.text_en)}</p>
        <p id="reading-uz-text" class="muted hidden" style="border-top:1px solid var(--border);padding-top:8px;">${esc(r.text_uz)}</p>
        ${rQs}
      </div>
      <div class="card">
        <h3 style="margin:0 0 6px;">Gapirish mashqi</h3>
        <div class="muted" style="margin-bottom:8px;">${esc(s.pronunciation_focus || '')}</div>
        ${repeatList}
        <div style="margin-top:10px;"><strong>Monolog:</strong> ${esc(s.short_monologue || '')}</div>
        <button class="btn btn-green btn-sm" id="btn-mark-speaking" style="margin-top:10px;">
          ${l.progress.speaking_completed ? 'Gapirish bajarildi ✓' : 'Gapirishni bajardim ✓'}
        </button>
      </div>
      <div class="card">
        <h3 style="margin:0 0 6px;">Yozish topshirig‘i</h3>
        <p style="margin:0 0 8px;">${esc(w.task_uz || '')}</p>
        <textarea id="writing-user-input" class="input" rows="3" placeholder="Bu yerga inglizcha yozing..."></textarea>
        <div class="row" style="margin-top:8px;">
          <button class="btn btn-soft btn-sm reveal-ans-btn" data-ans="${esc(w.model_answer || '')}">Namuna javob</button>
          <button class="btn btn-green btn-sm" id="btn-mark-writing">
            ${l.progress.writing_completed ? 'Yozish bajarildi ✓' : 'Yozishni saqlash ✓'}
          </button>
        </div>
      </div>
    `;
  }

  function renderLessonExercises(l) {
    const ex = l.exercises;
    const st = state.exState;

    const mcHtml = ex.multiple_choice
      .map((m, idx) => {
        const picked = st.mc[m.id];
        const opts = m.options
          .map((op, oi) => {
            let cls = 'option-btn mc-opt';
            if (st.graded) {
              if (oi === m.correct_index) cls += ' correct';
              else if (oi === picked) cls += ' wrong';
            } else if (oi === picked) {
              cls += ' selected';
            }
            return `<button class="${cls}" data-id="${esc(m.id)}" data-oi="${oi}" type="button">${esc(op)}</button>`;
          })
          .join('');
        return `<div class="card">
          <strong>${idx + 1}. ${esc(m.q)}</strong>
          <div style="margin-top:8px;">${opts}</div>
          ${st.graded ? `<div class="muted">${esc(m.explanation_uz || '')}</div>` : ''}
        </div>`;
      })
      .join('');

    const fbHtml = ex.fill_in_blank
      .map((m, idx) => {
        const val = st.fb[m.id] || '';
        const isOk = st.graded && normText(val) === normText(m.answer);
        return `<div class="card">
          <strong>Bo‘sh joyni to‘ldiring #${idx + 1}:</strong>
          <div style="margin:6px 0;">${esc(m.sentence)}</div>
          ${m.hint_uz ? `<div class="muted" style="margin-bottom:6px;">Izoh: ${esc(m.hint_uz)}</div>` : ''}
          <input class="input fb-input" data-id="${esc(m.id)}" value="${esc(val)}" placeholder="Javobni yozing..." />
          ${st.graded ? `<div style="margin-top:6px;color:${isOk ? 'var(--green)' : 'var(--red)'};">${isOk ? 'To‘g‘ri ✓' : 'To‘g‘ri javob: ' + esc(m.answer)}</div>` : ''}
        </div>`;
      })
      .join('');

    const sbHtml = ex.sentence_building
      .map((m, idx) => {
        const pickedIdx = st.sb[m.id] || [];
        const sentence = pickedIdx.map((wi) => m.words[wi]).join(' ');
        const isOk = st.graded && normText(sentence) === normText(m.answer);
        const tray = pickedIdx
          .map((wi, pos) => `<button class="word-chip sb-remove" data-id="${esc(m.id)}" data-pos="${pos}" type="button">${esc(m.words[wi])}</button>`)
          .join('');
        const bank = m.words
          .map((w, wi) => `<button class="word-chip sb-add ${pickedIdx.includes(wi) ? 'used' : ''}" data-id="${esc(m.id)}" data-wi="${wi}" type="button">${esc(w)}</button>`)
          .join('');
        return `<div class="card">
          <strong>Gap tuzing #${idx + 1}:</strong>
          <div class="muted">${esc(m.uz_hint || '')}</div>
          <div class="answer-tray" style="margin-top:8px;">${tray || '<span class="muted">So‘zlarni tanlang...</span>'}</div>
          <div class="word-bank">${bank}</div>
          ${st.graded ? `<div style="color:${isOk ? 'var(--green)' : 'var(--red)'};">${isOk ? 'To‘g‘ri ✓' : 'Namuna: ' + esc(m.answer)}</div>` : ''}
        </div>`;
      })
      .join('');

    const trHtml = ex.translation
      .map((m, idx) => {
        const val = st.tr[m.id] || '';
        const isOk = st.graded && normText(val) === normText(m.answer);
        return `<div class="card">
          <strong>Tarjima #${idx + 1} (${esc(m.direction)}):</strong>
          <div style="margin:6px 0;">${esc(m.source)}</div>
          <input class="input tr-input" data-id="${esc(m.id)}" value="${esc(val)}" placeholder="Tarjimasini yozing..." />
          ${st.graded ? `<div style="margin-top:6px;color:${isOk ? 'var(--green)' : 'var(--amber)'};">${isOk ? 'A’lo ✓' : 'Namuna: ' + esc(m.answer)}</div>` : ''}
        </div>`;
      })
      .join('');

    const banner = st.graded
      ? `<div class="card" style="background:${st.score >= 80 ? 'var(--green-soft)' : 'var(--amber-soft)'};">
           <strong>Natija: ${st.score}%</strong>
           <div class="muted">${st.score >= 80 ? 'Tabriklaymiz! Dars muvaffaqiyatli yakunlandi (≥80%).' : '80% dan yuqori ball olish uchun xatolarni tuzatib qayta tekshiring.'}</div>
         </div>`
      : '';

    return `
      ${banner}
      ${mcHtml}
      ${fbHtml}
      ${sbHtml}
      ${trHtml}
      <button class="btn btn-primary" id="btn-grade-exercises" style="width:100%;margin-top:4px;">Tekshirish va Saqlash</button>
    `;
  }

  function renderLessonRoleplay(l) {
    const rps = l.ai_roleplays || [];
    if (!rps.length) return '<div class="card">Roleplay ssenariylari mavjud emas.</div>';
    const rp = rps[state.roleplayIdx] || rps[0];
    const switcher = rps
      .map((r, i) => `<button class="pill ${i === state.roleplayIdx ? 'active' : ''}" data-rpi="${i}">Ssenariy ${i + 1}</button>`)
      .join('');

    if (state.roleplayTurns.length === 0) {
      state.roleplayTurns.push({
        who: rp.ai_role,
        text: `Hello! Let's practice: "${rp.scenario}". You start or reply using: ${rp.useful_expressions[0] || 'Hello'}.`,
      });
    }

    const chatHtml = state.roleplayTurns
      .map(
        (t) => `<div class="bubble ${t.who === 'Siz' ? 'right' : 'left'}">
          <div style="font-size:12px;font-weight:700;">${esc(t.who)}</div>
          <div>${esc(t.text)}</div>
        </div>`
      )
      .join('');

    const chips = (rp.useful_expressions || [])
      .map((ex) => `<button class="word-chip rp-chip" data-txt="${esc(ex)}" type="button">${esc(ex)}</button>`)
      .join('');

    const criteria = (rp.completion_criteria || []).map((c) => `<li>${esc(c)}</li>`).join('');

    return `
      <div class="pill-bar">${switcher}</div>
      <div class="card">
        <strong>${esc(rp.scenario)}</strong>
        <div class="muted" style="margin-top:4px;">Rolingiz: ${esc(rp.learner_role)} • Maqsad: ${esc(rp.goal)}</div>
        <div class="word-bank" style="margin-top:8px;">${chips}</div>
        <div style="margin:10px 0;">${chatHtml}</div>
        <div class="row">
          <input id="rp-input" class="input" placeholder="Inglizcha javob yozing..." />
          <button class="btn btn-primary btn-sm" id="rp-send">Yuborish</button>
        </div>
        <ul class="muted" style="margin:10px 0 0;padding-left:18px;">${criteria}</ul>
      </div>
    `;
  }

  function wireLessonBodyEvents(l) {
    mainEl.querySelectorAll('.vocab-card').forEach((card) => {
      card.addEventListener('click', (e) => {
        if (e.target.closest('button')) return;
        card.querySelector('.vocab-back')?.classList.toggle('hidden');
        card.querySelector('.tap-hint')?.classList.toggle('hidden');
      });
    });

    mainEl.querySelectorAll('.speak-btn').forEach((b) =>
      b.addEventListener('click', (e) => {
        e.stopPropagation();
        speakWord(b.dataset.word);
      })
    );

    mainEl.querySelectorAll('.srs-btn').forEach((b) =>
      b.addEventListener('click', async (e) => {
        e.stopPropagation();
        await apiPost('/api/progress/vocab', { vocab_id: b.dataset.vid, remembered: b.dataset.ok === '1' });
        showToast(b.dataset.ok === '1' ? 'Lug‘at o‘zlashtirildi ✓' : 'Takrorlashga qo‘shildi');
      })
    );

    mainEl.querySelectorAll('.rate-btn').forEach((b) =>
      b.addEventListener('click', () => {
        const audio = document.getElementById('lesson-audio');
        if (audio) audio.playbackRate = parseFloat(b.dataset.rate);
      })
    );

    document.getElementById('toggle-uz-dialogue')?.addEventListener('click', () => {
      mainEl.querySelectorAll('.uz-line').forEach((el) => el.classList.toggle('hidden'));
    });

    mainEl.querySelectorAll('.listen-opt').forEach((b) =>
      b.addEventListener('click', () => {
        state.listenAnswers[Number(b.dataset.qi)] = Number(b.dataset.oi);
        renderLessonView();
      })
    );

    mainEl.querySelectorAll('.reveal-ans-btn').forEach((b) =>
      b.addEventListener('click', () => {
        b.textContent = b.dataset.ans;
      })
    );

    document.getElementById('toggle-reading-uz')?.addEventListener('click', () => {
      document.getElementById('reading-uz-text')?.classList.toggle('hidden');
    });

    document.getElementById('btn-mark-speaking')?.addEventListener('click', async () => {
      l.progress.speaking_completed = 1;
      await apiPost('/api/progress/lesson', {
        lesson_id: l.lesson_id,
        exercise_score_percent: l.progress.exercise_score_percent || 0,
        speaking_completed: 1,
        writing_completed: l.progress.writing_completed || 0,
      });
      showToast('Gapirish mashqi saqlandi ✓');
      renderLessonView();
    });

    document.getElementById('btn-mark-writing')?.addEventListener('click', async () => {
      l.progress.writing_completed = 1;
      await apiPost('/api/progress/lesson', {
        lesson_id: l.lesson_id,
        exercise_score_percent: l.progress.exercise_score_percent || 0,
        speaking_completed: l.progress.speaking_completed || 0,
        writing_completed: 1,
      });
      showToast('Yozish mashqi saqlandi ✓');
      renderLessonView();
    });

    mainEl.querySelectorAll('.mc-opt').forEach((b) =>
      b.addEventListener('click', () => {
        state.exState.mc[b.dataset.id] = Number(b.dataset.oi);
        state.exState.graded = false;
        renderLessonView();
      })
    );

    mainEl.querySelectorAll('.fb-input').forEach((inp) =>
      inp.addEventListener('input', () => {
        state.exState.fb[inp.dataset.id] = inp.value;
      })
    );

    mainEl.querySelectorAll('.tr-input').forEach((inp) =>
      inp.addEventListener('input', () => {
        state.exState.tr[inp.dataset.id] = inp.value;
      })
    );

    mainEl.querySelectorAll('.sb-add').forEach((b) =>
      b.addEventListener('click', () => {
        const id = b.dataset.id;
        const wi = Number(b.dataset.wi);
        const arr = state.exState.sb[id] || [];
        if (!arr.includes(wi)) arr.push(wi);
        state.exState.sb[id] = arr;
        renderLessonView();
      })
    );

    mainEl.querySelectorAll('.sb-remove').forEach((b) =>
      b.addEventListener('click', () => {
        const id = b.dataset.id;
        const pos = Number(b.dataset.pos);
        const arr = state.exState.sb[id] || [];
        arr.splice(pos, 1);
        state.exState.sb[id] = arr;
        renderLessonView();
      })
    );

    document.getElementById('btn-grade-exercises')?.addEventListener('click', async () => {
      const ex = l.exercises;
      let total = 0;
      let correct = 0;
      for (const m of ex.multiple_choice) {
        total++;
        if (state.exState.mc[m.id] === m.correct_index) correct++;
      }
      for (const m of ex.fill_in_blank) {
        total++;
        if (normText(state.exState.fb[m.id]) === normText(m.answer)) correct++;
      }
      for (const m of ex.sentence_building) {
        total++;
        const s = (state.exState.sb[m.id] || []).map((wi) => m.words[wi]).join(' ');
        if (normText(s) === normText(m.answer)) correct++;
      }
      for (const m of ex.translation) {
        total++;
        if (normText(state.exState.tr[m.id]) === normText(m.answer)) correct++;
      }
      const score = total ? Math.round((correct / total) * 100) : 100;
      state.exState.graded = true;
      state.exState.score = score;
      l.progress.exercise_score_percent = Math.max(l.progress.exercise_score_percent || 0, score);
      if (score >= 80) l.progress.status = 'completed';

      await apiPost('/api/progress/lesson', {
        lesson_id: l.lesson_id,
        exercise_score_percent: score,
        speaking_completed: l.progress.speaking_completed || 0,
        writing_completed: l.progress.writing_completed || 0,
      });
      showToast(`Mashqlar saqlandi: ${score}%`);
      renderLessonView();
    });

    mainEl.querySelectorAll('[data-rpi]').forEach((b) =>
      b.addEventListener('click', () => {
        state.roleplayIdx = Number(b.dataset.rpi);
        state.roleplayTurns = [];
        renderLessonView();
      })
    );

    mainEl.querySelectorAll('.rp-chip').forEach((b) =>
      b.addEventListener('click', () => {
        const inp = document.getElementById('rp-input');
        if (inp) {
          inp.value = inp.value ? `${inp.value} ${b.dataset.txt}` : b.dataset.txt;
          inp.focus();
        }
      })
    );

    document.getElementById('rp-send')?.addEventListener('click', () => {
      const inp = document.getElementById('rp-input');
      const txt = inp?.value.trim();
      if (!txt) return;
      const rp = l.ai_roleplays[state.roleplayIdx];
      state.roleplayTurns.push({ who: 'Siz', text: txt });
      const turnNum = state.roleplayTurns.filter((t) => t.who === 'Siz').length;
      const nextExpr = rp.useful_expressions[turnNum % rp.useful_expressions.length] || '';
      const aiReply =
        turnNum >= 3
          ? `Great job! You completed the scenario "${rp.scenario}". Keep practicing "${nextExpr}".`
          : `Good! Try including "${nextExpr}" in your next sentence.`;
      state.roleplayTurns.push({ who: rp.ai_role, text: aiReply });
      renderLessonView();
    });
  }

  async function renderVocabulary() {
    setNavbar('Lug‘at (10,560 so‘z)', false, '');
    mainEl.innerHTML = '<div class="loading-box">Lug‘at yuklanmoqda...</div>';
    try {
      const params = new URLSearchParams({
        level: state.vocabLevel,
        q: state.vocabQuery,
        due_only: state.vocabDueOnly ? '1' : '0',
        limit: '40',
      });
      const data = await apiGet(`/api/vocabulary?${params.toString()}`);
      state.vocabItems = data.items;
      state.vocabTotal = data.total;

      const pills = ['', ...LEVELS]
        .map((lv) => `<button class="pill ${state.vocabLevel === lv ? 'active' : ''}" data-vlv="${lv}">${lv || 'Hammasi'}</button>`)
        .join('');

      const rows = data.items
        .map(
          (v) => `<div class="card">
            <div class="row">
              <div>
                <strong style="color:var(--primary);font-size:17px;">${esc(v.en)}</strong>
                <span class="badge" style="margin-left:4px;">${esc(v.level_code)}</span>
                <div class="ipa">${esc(v.ipa)} • [${esc(v.pronunciation_uz)}]</div>
              </div>
              <button class="btn btn-soft btn-sm speak-word" data-w="${esc(v.en)}">&#128266;</button>
            </div>
            <div style="margin-top:6px;"><strong>${esc(v.uz)}</strong></div>
            <div class="muted" style="margin-top:4px;">${esc(v.example_en)} — ${esc(v.example_uz)}</div>
          </div>`
        )
        .join('');

      mainEl.innerHTML = `
        <div class="card">
          <input id="vocab-search" class="input" value="${esc(state.vocabQuery)}" placeholder="So‘z yoki tarjima qidiring..." />
          <div class="row" style="margin-top:10px;">
            <span class="muted">Topildi: ${data.total} ta</span>
            <button class="btn btn-soft btn-sm" id="btn-due-toggle">${state.vocabDueOnly ? 'Barchasi' : 'Takrorlash (SRS)'}</button>
          </div>
        </div>
        <div class="pill-bar">${pills}</div>
        ${rows || '<div class="card">Hech narsa topilmadi.</div>'}
      `;

      let timer;
      document.getElementById('vocab-search')?.addEventListener('input', (e) => {
        state.vocabQuery = e.target.value;
        clearTimeout(timer);
        timer = setTimeout(renderVocabulary, 280);
      });
      document.getElementById('btn-due-toggle')?.addEventListener('click', () => {
        state.vocabDueOnly = !state.vocabDueOnly;
        renderVocabulary();
      });
      mainEl.querySelectorAll('[data-vlv]').forEach((b) =>
        b.addEventListener('click', () => {
          state.vocabLevel = b.dataset.vlv;
          renderVocabulary();
        })
      );
      mainEl.querySelectorAll('.speak-word').forEach((b) =>
        b.addEventListener('click', () => speakWord(b.dataset.w))
      );
    } catch (err) {
      mainEl.innerHTML = `<div class="card">Lug‘atni yuklab bo‘lmadi: ${esc(err.message)}</div>`;
    }
  }

  async function renderAssessments() {
    state.stack = [() => renderAssessments()];
    setNavbar('Testlar va Nazorat', false, '');
    mainEl.innerHTML = '<div class="loading-box">Testlar yuklanmoqda...</div>';
    try {
      const data = await apiGet('/api/assessments');
      const placement = data.items.find((x) => x.assessment_type === 'placement_test');
      const finals = data.items.filter((x) => x.assessment_type === 'level_final');
      const quizzes = data.items.filter((x) => x.assessment_type === 'unit_quiz').slice(0, 20);

      const renderRow = (a, label) => `<button class="list-item assess-open" data-aid="${esc(a.assessment_id)}">
        <div>
          <strong>${esc(label)}</strong>
          <div class="muted">${a.duration_minutes} daq • ${a.max_points || '?'} ball</div>
        </div>
        ${a.best_percent != null ? `<span class="badge ${a.passed ? 'green' : 'amber'}">${a.best_percent}%</span>` : '<span class="badge">Boshlash</span>'}
      </button>`;

      mainEl.innerHTML = `
        <h3 style="margin:4px 4px 8px;font-size:16px;">Darajani aniqlash</h3>
        ${placement ? renderRow(placement, 'Placement Test (A1–C1)') : ''}
        <h3 style="margin:12px 4px 8px;font-size:16px;">Daraja yakuniy imtihonlari</h3>
        ${finals.map((f) => renderRow(f, `${f.level_code} Yakuniy imtihon`)).join('')}
        <h3 style="margin:12px 4px 8px;font-size:16px;">Bo‘lim testlari (birinchi 20 ta)</h3>
        ${quizzes.map((q) => renderRow(q, `${q.unit_id} Nazorat testi`)).join('')}
      `;
      mainEl.querySelectorAll('.assess-open').forEach((b) =>
        b.addEventListener('click', () => openAssessment(b.dataset.aid))
      );
    } catch (err) {
      mainEl.innerHTML = `<div class="card">Testlarni yuklab bo‘lmadi: ${esc(err.message)}</div>`;
    }
  }

  async function openAssessment(assessmentId) {
    pushView(() => openAssessment(assessmentId));
    setNavbar(assessmentId, true, '');
    mainEl.innerHTML = '<div class="loading-box">Test yuklanmoqda...</div>';
    try {
      const a = await apiGet(`/api/assessments/${assessmentId}`);
      state.activeAssessment = a;
      state.assessmentAnswers = {};
      state.assessmentResult = null;
      renderAssessmentRunner();
    } catch (err) {
      mainEl.innerHTML = `<div class="card">Test topilmadi: ${esc(err.message)}</div>`;
    }
  }

  function renderAssessmentRunner() {
    const a = state.activeAssessment;
    const res = state.assessmentResult;
    setNavbar(a.assessment_id, true, `${a.duration_minutes} daq`);

    const itemsHtml = a.items
      .map((item, idx) => {
        if (item.type === 'multiple_choice') {
          const picked = state.assessmentAnswers[idx];
          const opts = item.options
            .map((op, oi) => {
              let cls = 'option-btn a-mc';
              if (res) {
                if (oi === item.correct_index) cls += ' correct';
                else if (oi === picked) cls += ' wrong';
              } else if (oi === picked) {
                cls += ' selected';
              }
              return `<button class="${cls}" data-idx="${idx}" data-oi="${oi}" type="button">${esc(op)}</button>`;
            })
            .join('');
          return `<div class="card">
            <div class="row"><strong>${idx + 1}. ${esc(item.q)}</strong>${item.level_tag ? `<span class="badge">${esc(item.level_tag)}</span>` : ''}</div>
            <div style="margin-top:8px;">${opts}</div>
          </div>`;
        }
        const val = state.assessmentAnswers[idx] || '';
        const ok = res && normText(val) === normText(item.answer);
        return `<div class="card">
          <strong>${idx + 1}. ${esc(item.q || item.sentence || '')}</strong>
          <input class="input a-text" data-idx="${idx}" value="${esc(val)}" placeholder="Javob..." style="margin-top:8px;" />
          ${res ? `<div style="margin-top:6px;color:${ok ? 'var(--green)' : 'var(--red)'};">${ok ? 'To‘g‘ri ✓' : 'To‘g‘ri javob: ' + esc(item.answer)}</div>` : ''}
        </div>`;
      })
      .join('');

    const resCard = res
      ? `<div class="card" style="background:${res.passed ? 'var(--green-soft)' : 'var(--amber-soft)'};">
           <strong>Natija: ${res.score}/${res.max} (${res.percent}%)</strong>
           ${res.recLevel ? `<div style="margin-top:4px;">Tavsiya etilgan daraja: <strong>${esc(res.recLevel)}</strong></div>` : ''}
         </div>`
      : '';

    mainEl.innerHTML = `
      ${resCard}
      ${itemsHtml}
      <button class="btn btn-primary" id="btn-submit-assessment" style="width:100%;">Testni yakunlash</button>
    `;

    mainEl.querySelectorAll('.a-mc').forEach((b) =>
      b.addEventListener('click', () => {
        if (state.assessmentResult) return;
        state.assessmentAnswers[Number(b.dataset.idx)] = Number(b.dataset.oi);
        renderAssessmentRunner();
      })
    );
    mainEl.querySelectorAll('.a-text').forEach((inp) =>
      inp.addEventListener('input', () => {
        state.assessmentAnswers[Number(inp.dataset.idx)] = inp.value;
      })
    );
    document.getElementById('btn-submit-assessment')?.addEventListener('click', async () => {
      let score = 0;
      let max = 0;
      const byLevel = { A1: [0, 0], A2: [0, 0], B1: [0, 0], B2: [0, 0], C1: [0, 0] };
      a.items.forEach((item, idx) => {
        const pts = Number(item.points || 1);
        max += pts;
        let ok = false;
        if (item.type === 'multiple_choice') ok = state.assessmentAnswers[idx] === item.correct_index;
        else ok = normText(state.assessmentAnswers[idx]) === normText(item.answer);
        if (ok) score += pts;
        if (item.level_tag && byLevel[item.level_tag]) {
          byLevel[item.level_tag][1] += 1;
          if (ok) byLevel[item.level_tag][0] += 1;
        }
      });
      let recLevel = null;
      if (a.assessment_id === 'PLACEMENT') {
        recLevel = 'A1';
        for (const lv of LEVELS) {
          const [c, t] = byLevel[lv];
          if (t > 0 && c / t >= 0.6) recLevel = lv;
        }
      }
      const saved = await apiPost('/api/progress/assessment', {
        assessment_id: a.assessment_id,
        score_points: score,
        max_points: max,
        pass_percent: a.pass_percent || 75,
        recommended_level: recLevel,
      });
      state.assessmentResult = { score, max, percent: saved.percent, passed: saved.passed, recLevel };
      showToast(`Test yakunlandi: ${saved.percent}%`);
      renderAssessmentRunner();
    });
  }

  async function renderProfile() {
    setNavbar('Profil va Sozlamalar', false, '');
    mainEl.innerHTML = '<div class="loading-box">Yuklanmoqda...</div>';
    try {
      const prog = await apiGet('/api/progress');
      const p = prog.profile;
      const cachedUnits = JSON.parse(localStorage.getItem('offline_units') || '[]');
      const levelOpts = LEVELS.map((lv) => `<option value="${lv}" ${p.current_level === lv ? 'selected' : ''}>${lv}</option>`).join('');

      mainEl.innerHTML = `
        <div class="card">
          <h3 style="margin:0 0 10px;">O‘quvchi profili</h3>
          <div class="stack">
            <label class="muted">Ismingiz</label>
            <input id="prof-name" class="input" value="${esc(p.first_name)}" />
            <label class="muted">Joriy daraja</label>
            <select id="prof-level" class="select">${levelOpts}</select>
            <label class="muted">Kunlik maqsad (daqiqa)</label>
            <input id="prof-goal" class="input" type="number" min="5" max="120" value="${p.daily_goal_minutes}" />
            <button id="btn-save-profile" class="btn btn-primary" style="margin-top:6px;">Saqlash</button>
          </div>
        </div>
        <div class="card">
          <h3 style="margin:0 0 8px;">Natijalar</h3>
          <div class="row"><span>Yakunlangan darslar</span><strong>${prog.completed_lessons} / 864</strong></div>
          <div class="row" style="margin-top:6px;"><span>O‘zlashtirilgan so‘zlar</span><strong>${prog.vocab_mastered}</strong></div>
          <div class="row" style="margin-top:6px;"><span>Topshirilgan testlar</span><strong>${prog.passed_assessments}</strong></div>
          <div class="row" style="margin-top:6px;"><span>Offline saqlangan bo‘limlar</span><strong>${cachedUnits.length} ta</strong></div>
        </div>
        <div class="card">
          <strong>iPhone’ga o‘rnatish bo‘yicha eslatma</strong>
          <p class="muted" style="margin:6px 0 0;">Safari brauzerida pastki paneldagi <strong>Ulashish (Share)</strong> belgisini bosib, <strong>"Add to Home Screen"</strong> ni tanlang. Shundan so‘ng ilova iPhone asosiy ekranidan mustaqil ilova kabi ochiladi.</p>
        </div>
      `;

      document.getElementById('btn-save-profile')?.addEventListener('click', async () => {
        await apiPost('/api/profile', {
          first_name: document.getElementById('prof-name').value,
          current_level: document.getElementById('prof-level').value,
          daily_goal_minutes: Number(document.getElementById('prof-goal').value),
        });
        showToast('Profil saqlandi ✓');
      });
    } catch (err) {
      mainEl.innerHTML = `<div class="card">Profil yuklanmadi: ${esc(err.message)}</div>`;
    }
  }

  if ('serviceWorker' in navigator) {
    window.addEventListener('load', () => {
      navigator.serviceWorker.register('/sw.js').catch(() => {});
    });
  }

  renderCurrentTab();
})();
