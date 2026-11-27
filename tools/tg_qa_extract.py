# -*- coding: utf-8 -*-
"""
从 Telegram Desktop 导出的聊天记录（JSON）里提取「客户问题 → 我方答复」，
按 AppPush / WebPush / 通用 / 其他 分类，并标出技术类问题。

完全在本机运行，不联网，不需要登录 Telegram。

用法（PowerShell）：
  python tools/tg_qa_extract.py "D:/Telegram Export/result.json" --staff "你的名字,同事A,EngageLab Support" --out qa_report

  --staff     我方人员的显示名或用户名（逗号分隔，部分匹配即可）。他们发的消息算“答复”，其他人算“客户”。
  --tech-only 只输出技术类问题
  --since     只看某天之后的消息，例如 2026-01-01
  --window    没有用“回复”功能时，客户提问后多少分钟内我方的发言算答复（默认 120）

输出：
  <out>.md   按分类整理的问答，方便阅读和放进日报
  <out>.csv  每行一条问答，可用 Excel 打开筛选（UTF-8 BOM）
"""
import argparse
import csv
import json
import re
import sys
from collections import defaultdict
from datetime import datetime, timedelta

# ---------------------------------------------------------------------------
# 关键词（小写匹配）。可以按实际群聊内容增删。
# ---------------------------------------------------------------------------
CATEGORY_KEYWORDS = {
    'AppPush': [
        'apppush', 'app push', 'android', 'ios', 'apns', 'fcm', 'firebase', 'google-services',
        '厂商', '小米', 'xiaomi', '华为', 'huawei', 'hms', 'oppo', 'vivo', '荣耀', 'honor', '魅族', 'meizu',
        'harmony', '鸿蒙', 'flutter', 'unity', 'react native', 'uni-app', 'uniapp', 'cocos', 'cordova',
        'registrationid', 'registration id', 'regid', '应用内消息', 'in-app', 'inapp', '自定义消息',
        'custom message', '通知栏', '角标', 'badge', 'aar', 'gradle', 'manifest', 'xcode', 'p8', 'p12',
        '证书', 'voip', '杀进程', '被杀', '后台', '保活',
    ],
    'WebPush': [
        'webpush', 'web push', '网页', '浏览器', 'browser', 'chrome', 'safari', 'firefox', 'edge',
        'service worker', 'serviceworker', 'sw.js', 'vapid', 'https', '域名', 'domain', '站点', 'website',
        '订阅', 'subscribe', 'permission prompt', '弹窗授权', 'user_str', 'web sdk',
    ],
    '通用': [
        'api', 'rest', '接口', 'sdk', 'appkey', 'app key', 'token', 'master secret', '鉴权', '控制台', 'console', '统计', '报表',
        '送达率', '到达率', '点击率', 'delivery', 'tag', '标签', 'alias', '别名', '分群', 'segment',
        '定时', 'schedule', 'a/b', 'ab测试', 'webhook', '回调', '价格', '计费', '套餐', 'quota', '额度',
    ],
}

TECH_KEYWORDS = [
    'sdk', 'api', '接口', '集成', 'integrat', '报错', 'error', 'exception', 'crash', '闪退', 'code',
    '返回', '回调', 'callback', 'token', 'registrationid', 'registration id', '证书', 'certificate',
    'fcm', 'apns', '厂商', 'channel', '通道', 'gradle', 'manifest', 'xcode', 'json', 'payload',
    'extras', '附加字段', 'deeplink', 'intent', 'service worker', 'https', 'vapid', '收不到', '没收到',
    'not receiv', 'fail', '失败', '延迟', 'delay', '送达', 'deliver', '日志', 'log', '版本', 'version',
    'android', 'ios', 'flutter', 'unity', 'webhook', '鉴权', 'auth', '403', '401', '404', '500',
]

QUESTION_HINTS = [
    '?', '？', '吗', '么', '呢', '如何', '怎么', '怎样', '为什么', '为啥', '是否', '能不能', '可不可以',
    '有没有', '请问', '咨询', '求助', '收不到', '没收到', '不行', '失败', '报错', '问题',
    'how', 'why', 'what', 'when', 'where', 'can ', 'could ', 'does ', 'do ', 'is it', 'is there',
    'any way', 'not working', "doesn't", "can't", 'cannot', 'error', 'issue', 'problem', 'help',
]


def flatten_text(t):
    """Telegram 导出的 text 可能是字符串，也可能是 [str | {type, text}] 列表。"""
    if isinstance(t, str):
        return t
    if isinstance(t, list):
        return ''.join(x if isinstance(x, str) else str(x.get('text', '')) for x in t)
    return ''


def load_messages(path):
    with open(path, encoding='utf-8') as f:
        data = json.load(f)
    chats = []
    if 'messages' in data:                       # 单个聊天导出
        chats.append((data.get('name', '聊天'), data['messages']))
    elif 'chats' in data:                        # 整个账号导出
        for c in data['chats'].get('list', []):
            chats.append((c.get('name', '聊天'), c.get('messages', [])))
    else:
        sys.exit('无法识别的 JSON：请用 Telegram Desktop 的“导出聊天记录”，格式选 JSON。')
    out = []
    for chat_name, msgs in chats:
        for m in msgs:
            if m.get('type') != 'message':
                continue
            text = flatten_text(m.get('text', '')).strip()
            if not text:
                continue
            out.append({
                'chat': chat_name,
                'id': m.get('id'),
                'date': datetime.fromisoformat(m['date']),
                'sender': m.get('from') or m.get('actor') or '',
                'sender_id': m.get('from_id', ''),
                'reply_to': m.get('reply_to_message_id'),
                'text': text,
            })
    out.sort(key=lambda x: (x['chat'], x['date']))
    return out


def has_any(text, words):
    t = text.lower()
    return [w for w in words if w in t]


def is_question(text):
    return bool(has_any(text, QUESTION_HINTS))


def classify(text):
    hits = {cat: has_any(text, kws) for cat, kws in CATEGORY_KEYWORDS.items()}
    app, web = len(hits['AppPush']), len(hits['WebPush'])
    if app or web:
        cat = 'AppPush' if app >= web else 'WebPush'
        if app and web:
            cat = 'AppPush + WebPush'
    elif hits['通用']:
        cat = '通用'
    else:
        cat = '其他'
    tags = sorted({w for ws in hits.values() for w in ws})
    return cat, tags


def build_pairs(msgs, staff, window_min):
    is_staff = lambda m: any(s and (s in m['sender'].lower() or s in str(m['sender_id']).lower()) for s in staff)
    by_id = {(m['chat'], m['id']): m for m in msgs}
    answers = defaultdict(list)

    # 1) 我方用“回复”功能回复了客户的消息
    replied = set()
    for m in msgs:
        if is_staff(m) and m['reply_to'] is not None:
            q = by_id.get((m['chat'], m['reply_to']))
            if q and not is_staff(q):
                answers[(q['chat'], q['id'])].append(m)
                replied.add((m['chat'], m['id']))

    # 2) 没用“回复”功能：客户提问后，同一群里 window 分钟内、下一个客户问题出现前，我方的发言
    pairs = []
    for i, m in enumerate(msgs):
        if is_staff(m):
            continue
        key = (m['chat'], m['id'])
        if not is_question(m['text']) and key not in answers:
            continue
        if key not in answers:
            limit = m['date'] + timedelta(minutes=window_min)
            for n in msgs[i + 1:]:
                if n['chat'] != m['chat'] or n['date'] > limit:
                    break
                if not is_staff(n):
                    if n['sender'] == m['sender'] and not is_question(n['text']):
                        continue                 # 同一客户补充说明，继续往下找答复
                    if is_question(n['text']):
                        break                    # 出现下一个问题
                    continue
                if (n['chat'], n['id']) in replied:
                    continue                     # 这条是回复别的问题的
                answers[key].append(n)
        pairs.append((m, answers.get(key, [])))
    return pairs


def main():
    try:  # Windows 控制台默认编码可能不支持中文
        sys.stdout.reconfigure(encoding='utf-8', errors='replace')
    except Exception:
        pass
    ap = argparse.ArgumentParser(description='Telegram 群聊问答提取（AppPush / WebPush 分类）')
    ap.add_argument('json_path')
    ap.add_argument('--staff', required=True, help='我方人员名字或用户名，逗号分隔')
    ap.add_argument('--out', default='qa_report')
    ap.add_argument('--tech-only', action='store_true')
    ap.add_argument('--since')
    ap.add_argument('--window', type=int, default=120)
    a = ap.parse_args()

    staff = [s.strip().lower() for s in a.staff.split(',') if s.strip()]
    msgs = load_messages(a.json_path)
    if a.since:
        since = datetime.fromisoformat(a.since)
        msgs = [m for m in msgs if m['date'] >= since]

    rows = []
    for q, ans in build_pairs(msgs, staff, a.window):
        text_all = q['text'] + ' ' + ' '.join(x['text'] for x in ans)
        cat, tags = classify(q['text'])          # 先看客户的问题本身
        if cat in ('其他', '通用'):               # 问题里看不出是哪个产品，再结合答复判断
            cat2, tags = classify(text_all)
            if cat == '其他' or cat2 not in ('其他', '通用'):
                cat = cat2
        tech = bool(has_any(text_all, TECH_KEYWORDS))
        if a.tech_only and not tech:
            continue
        rows.append({
            '分类': cat, '技术类': '是' if tech else '否',
            '日期': q['date'].strftime('%Y-%m-%d %H:%M'), '群': q['chat'], '客户': q['sender'],
            '问题': q['text'],
            '答复人': '、'.join(sorted({x['sender'] for x in ans})) or '（未找到答复）',
            '答复': '\n'.join(x['text'] for x in ans),
            '关键词': ', '.join(tags),
        })

    order = ['AppPush', 'WebPush', 'AppPush + WebPush', '通用', '其他']
    rows.sort(key=lambda r: (order.index(r['分类']), r['日期']))

    with open(a.out + '.csv', 'w', encoding='utf-8-sig', newline='') as f:
        w = csv.DictWriter(f, fieldnames=list(rows[0].keys()) if rows else ['分类'])
        w.writeheader()
        w.writerows(rows)

    with open(a.out + '.md', 'w', encoding='utf-8') as f:
        f.write('# 客户群问答整理\n\n')
        f.write(f'来源：`{a.json_path}`　共 {len(rows)} 条问题'
                f'{"（只含技术类）" if a.tech_only else ""}\n\n')
        f.write('| 分类 | 问题数 | 技术类 | 没找到答复 |\n|---|---|---|---|\n')
        for c in order:
            rs = [r for r in rows if r['分类'] == c]
            if rs:
                f.write(f"| {c} | {len(rs)} | {sum(r['技术类'] == '是' for r in rs)} | "
                        f"{sum(r['答复人'] == '（未找到答复）' for r in rs)} |\n")
        for c in order:
            rs = [r for r in rows if r['分类'] == c]
            if not rs:
                continue
            f.write(f'\n## {c}（{len(rs)}）\n')
            for i, r in enumerate(rs, 1):
                f.write(f"\n### {i}. {r['问题'][:40].replace(chr(10), ' ')}{'…' if len(r['问题']) > 40 else ''}\n\n")
                f.write(f"- 时间：{r['日期']}　群：{r['群']}　客户：{r['客户']}　技术类：{r['技术类']}\n")
                f.write(f"- 关键词：{r['关键词'] or '—'}\n\n")
                f.write('**问题**\n\n> ' + r['问题'].replace('\n', '\n> ') + '\n\n')
                f.write(f"**答复（{r['答复人']}）**\n\n" if r['答复'] else "**答复**\n\n")
                f.write(('> ' + r['答复'].replace('\n', '\n> ')) if r['答复'] else '> （未找到答复）')
                f.write('\n\n**我的理解是否到位 / 需要补充的知识：**\n\n- \n')
    print(f'完成：{len(rows)} 条问题 → {a.out}.md / {a.out}.csv')


if __name__ == '__main__':
    main()
