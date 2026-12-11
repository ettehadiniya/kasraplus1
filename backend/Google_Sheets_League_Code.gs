const SHEET_NAME = 'Leaderboard';
const HEADERS = [
  'student_id',
  'nickname',
  'points',
  'streak_days',
  'weekly_percent',
  'accuracy_percent',
  'updated_at'
];

function getOrCreateSheet_() {
  const ss = SpreadsheetApp.getActiveSpreadsheet();
  let sheet = ss.getSheetByName(SHEET_NAME);
  if (!sheet) {
    sheet = ss.insertSheet(SHEET_NAME);
  }
  if (sheet.getLastRow() === 0) {
    sheet.appendRow(HEADERS);
  } else {
    const firstRow = sheet.getRange(1, 1, 1, HEADERS.length).getValues()[0];
    if (firstRow[0] !== 'student_id') {
      sheet.getRange(1, 1, 1, HEADERS.length).setValues([HEADERS]);
    }
  }
  return sheet;
}

function jsonResponse_(payload) {
  return ContentService
    .createTextOutput(JSON.stringify(payload))
    .setMimeType(ContentService.MimeType.JSON);
}

function upsertScore_(data) {
  const sheet = getOrCreateSheet_();
  const studentId = String(data.student_id || '').trim();
  const nickname = String(data.nickname || 'هنرجوی کسری').trim();
  if (!studentId) return { ok: false, error: 'missing_student_id' };

  const points = Number(data.points || 0);
  const streakDays = Number(data.streak_days || 0);
  const weeklyPercent = Number(data.weekly_percent || 0);
  const accuracyPercent = Number(data.accuracy_percent || 0);
  const updatedAt = String(data.updated_at || new Date().toISOString());

  const lastRow = sheet.getLastRow();
  let foundRow = -1;
  if (lastRow > 1) {
    const ids = sheet.getRange(2, 1, lastRow - 1, 1).getValues();
    for (let i = 0; i < ids.length; i++) {
      if (String(ids[i][0]).trim() === studentId) {
        foundRow = i + 2;
        break;
      }
    }
  }

  const rowValues = [studentId, nickname, points, streakDays, weeklyPercent, accuracyPercent, updatedAt];
  if (foundRow > 0) {
    sheet.getRange(foundRow, 1, 1, HEADERS.length).setValues([rowValues]);
  } else {
    sheet.appendRow(rowValues);
  }
  return { ok: true, student_id: studentId };
}

function getSortedLeaderboard_(limit) {
  const sheet = getOrCreateSheet_();
  const lastRow = sheet.getLastRow();
  if (lastRow <= 1) return [];

  const rows = sheet.getRange(2, 1, lastRow - 1, HEADERS.length).getValues();
  const entries = rows
    .filter(r => String(r[0] || '').trim() !== '')
    .map(r => ({
      studentId: String(r[0]).trim(),
      nickname: String(r[1] || 'هنرجو').trim(),
      points: Number(r[2] || 0),
      streakDays: Number(r[3] || 0),
      weeklyPercent: Number(r[4] || 0),
      accuracyPercent: Number(r[5] || 0),
      updatedAt: String(r[6] || '')
    }));

  entries.sort((a, b) => {
    if (b.points !== a.points) return b.points - a.points;
    if (b.weeklyPercent !== a.weeklyPercent) return b.weeklyPercent - a.weeklyPercent;
    return b.streakDays - a.streakDays;
  });

  const maxItems = limit && limit > 0 ? Math.min(limit, entries.length) : entries.length;
  return entries.slice(0, maxItems).map((item, idx) => ({
    rank: idx + 1,
    ...item
  }));
}

function doGet(e) {
  const params = (e && e.parameter) || {};
  const action = String(params.action || 'leaderboard');
  if (action === 'submit') {
    const res = upsertScore_(params);
    return jsonResponse_({ ok: res.ok, submitted: res, leaderboard: getSortedLeaderboard_(Number(params.limit || 50)) });
  }
  return jsonResponse_({ ok: true, leaderboard: getSortedLeaderboard_(Number(params.limit || 50)) });
}

function doPost(e) {
  let body = {};
  if (e && e.postData && e.postData.contents) {
    try { body = JSON.parse(e.postData.contents); } catch (_) { body = e.parameter || {}; }
  } else {
    body = e ? (e.parameter || {}) : {};
  }
  const res = upsertScore_(body);
  return jsonResponse_({ ok: res.ok, submitted: res, leaderboard: getSortedLeaderboard_(Number(body.limit || 50)) });
}
