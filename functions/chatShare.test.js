const {
  VIEW_CAP,
  isCrawler,
  renderChatShareHtml,
  renderUnavailableHtml,
  evaluateShareState,
} = require('./chatShare');

describe('isCrawler', () => {
  const crawlerUserAgents = [
    'WhatsApp/2.23.20.0',
    'facebookexternalhit/1.1',
    'Twitterbot/1.0',
    'Slackbot-LinkExpanding 1.0',
    'TelegramBot (like TwitterBot)',
    'LinkedInBot/1.0',
    'Discordbot/2.0',
    'Mozilla/5.0 (compatible; Googlebot/2.1; +http://www.google.com/bot.html)',
    'Mozilla/5.0 (compatible; bingbot/2.0)',
    'Mozilla/5.0 (compatible; redditbot/1.0)',
    'Pinterest/0.2',
    'Mozilla/5.0 (compatible; embedly/0.2)',
    'Applebot/0.1',
  ];

  test.each(crawlerUserAgents)('matches known crawler UA: %s', (ua) => {
    expect(isCrawler(ua)).toBe(true);
  });

  test('does not match a normal browser UA', () => {
    const chromeUa =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/119.0 Safari/537.36';
    expect(isCrawler(chromeUa)).toBe(false);
  });

  test('is case-insensitive', () => {
    expect(isCrawler('whatsapp/2.0')).toBe(true);
  });

  test('returns false for empty/undefined UA', () => {
    expect(isCrawler('')).toBe(false);
    expect(isCrawler(undefined)).toBe(false);
  });
});

describe('renderChatShareHtml (XSS escaping)', () => {
  test('escapes a malicious message body instead of rendering it', () => {
    const html = renderChatShareHtml({
      title: 'Chat title',
      createdAt: new Date('2026-01-01T10:00:00Z'),
      messages: [
        {
          isAgent: false,
          text: '<script>alert("xss")</script>',
          time: new Date('2026-01-01T10:01:00Z'),
        },
      ],
    });

    expect(html).not.toContain('<script>alert("xss")</script>');
    expect(html).toContain('&lt;script&gt;alert(&quot;xss&quot;)&lt;/script&gt;');
  });

  test('escapes a malicious title', () => {
    const html = renderChatShareHtml({
      title: '<img src=x onerror=alert(1)>',
      createdAt: new Date('2026-01-01T10:00:00Z'),
      messages: [],
    });

    expect(html).not.toContain('<img src=x onerror=alert(1)>');
    expect(html).toContain('&lt;img src=x onerror=alert(1)&gt;');
  });

  test('preserves newlines as <br> in escaped message text', () => {
    const html = renderChatShareHtml({
      title: 'Chat',
      createdAt: new Date('2026-01-01T10:00:00Z'),
      messages: [{ isAgent: true, text: 'line1\nline2', time: new Date() }],
    });

    expect(html).toContain('line1<br>line2');
  });
});

describe('renderUnavailableHtml', () => {
  test('renders a branded unavailable page', () => {
    const html = renderUnavailableHtml();
    expect(html).toContain('Este enlace ya no está disponible');
  });
});

describe('evaluateShareState (cap/expiry transaction branches)', () => {
  const now = new Date('2026-07-16T12:00:00Z');
  const future = new Date('2026-07-20T12:00:00Z');
  const past = new Date('2026-07-01T12:00:00Z');

  test('missing doc is unavailable', () => {
    const state = evaluateShareState({ exists: false, expiresAt: future, viewCount: 0 }, now);
    expect(state).toEqual({ ok: false, reason: 'missing' });
  });

  test('expired share is unavailable', () => {
    const state = evaluateShareState({ exists: true, expiresAt: past, viewCount: 3 }, now);
    expect(state).toEqual({ ok: false, reason: 'expired' });
  });

  test('view at cap-1 (24) is allowed (25th visit succeeds)', () => {
    const state = evaluateShareState(
      { exists: true, expiresAt: future, viewCount: VIEW_CAP - 1 },
      now
    );
    expect(state).toEqual({ ok: true, reason: null });
  });

  test('view at cap (25) is rejected (26th visit blocked)', () => {
    const state = evaluateShareState({ exists: true, expiresAt: future, viewCount: VIEW_CAP }, now);
    expect(state).toEqual({ ok: false, reason: 'capped' });
  });

  test('normal view within limits is allowed', () => {
    const state = evaluateShareState({ exists: true, expiresAt: future, viewCount: 10 }, now);
    expect(state).toEqual({ ok: true, reason: null });
  });
});
