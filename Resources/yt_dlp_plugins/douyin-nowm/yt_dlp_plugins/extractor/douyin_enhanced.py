import json
import re
import urllib.parse
from yt_dlp.extractor.common import InfoExtractor
from yt_dlp.extractor.tiktok import DouyinIE as _BuiltinDouyinIE
from yt_dlp.utils import ExtractorError, int_or_none, traverse_obj

MOBILE_UA = (
    'Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) '
    'AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Mobile/15E148 Safari/604.1'
)

AWEME_PATTERNS = (
    r'/(?:video|note|slides)/([0-9]{15,25})',
    r'[?&](?:modal_id|aweme_id|item_ids)=([0-9]{15,25})',
)


def _extract_douyin_aweme_id(ie, url):
    for pat in AWEME_PATTERNS:
        m = re.search(pat, url)
        if m:
            return m.group(1)

    urlh = ie._request_webpage(
        url, None,
        note='Resolving Douyin share link',
        headers={'User-Agent': MOBILE_UA}
    )
    final_url = urlh.url
    for pat in AWEME_PATTERNS:
        m = re.search(pat, final_url)
        if m:
            return m.group(1)

    raise ExtractorError(f'无法从该抖音链接提取作品 ID: {url}', expected=True)


def _extract_douyin_mobile_nowm(ie, aweme_id):
    share_url = f'https://www.iesdouyin.com/share/video/{aweme_id}/'
    webpage = ie._download_webpage(
        share_url, aweme_id,
        note='Downloading Douyin watermark-free metadata',
        headers={'User-Agent': MOBILE_UA}
    )
    m = re.search(r'window\._ROUTER_DATA\s*=\s*(\{.*?\})\s*</script>', webpage, re.S)
    if not m:
        raise ExtractorError(
            '抖音分享页触发风控验证，请在软件顶部将 Cookie 来源切换为对应浏览器后重试',
            expected=True
        )

    router_data = json.loads(m.group(1))
    loader_data = router_data.get('loaderData') or {}
    item = None
    for val in loader_data.values():
        if isinstance(val, dict) and 'videoInfoRes' in val:
            items = traverse_obj(val, ('videoInfoRes', 'item_list', {list})) or []
            if items:
                item = items[0]
                break

    if not item:
        raise ExtractorError(f'抖音作品 {aweme_id} 不存在、已删除或仅作者可见', expected=True)

    video = item.get('video') or {}
    play_addr = video.get('play_addr') or {}
    uri = play_addr.get('uri')
    raw_urls = play_addr.get('url_list') or []

    width = int_or_none(video.get('width'))
    height = int_or_none(video.get('height'))
    duration_ms = int_or_none(video.get('duration'))
    duration = (duration_ms / 1000.0) if duration_ms else None

    formats = []
    seen_urls = set()

    # Bitrate variants if provided by SSR
    for idx, br in enumerate(traverse_obj(video, ('bit_rate', {list})) or []):
        if not isinstance(br, dict):
            continue
        br_urls = traverse_obj(br, ('play_addr', 'url_list', {list})) or []
        br_w = int_or_none(traverse_obj(br, ('play_addr', 'width'))) or width
        br_h = int_or_none(traverse_obj(br, ('play_addr', 'height'))) or height
        tbr = int_or_none(br.get('bit_rate'), scale=1000)
        gear = br.get('gear_name') or f'br-{idx}'
        for u_idx, raw_u in enumerate(br_urls):
            nowm_u = raw_u.replace('/playwm/', '/play/').replace('playwm', 'play')
            if nowm_u in seen_urls:
                continue
            seen_urls.add(nowm_u)
            formats.append({
                'format_id': f'nowm-{gear}-{u_idx}',
                'url': nowm_u,
                'ext': 'mp4',
                'vcodec': 'h265' if br.get('is_h265') == 1 else 'h264',
                'acodec': 'aac',
                'width': br_w,
                'height': br_h,
                'tbr': tbr,
                'quality': 30,
                'http_headers': {'User-Agent': MOBILE_UA, 'Referer': 'https://www.douyin.com/'},
            })

    # Direct play_addr watermark-free stream (preserves original encoded canvas size)
    for idx, raw_u in enumerate(raw_urls):
        nowm_u = raw_u.replace('/playwm/', '/play/').replace('playwm', 'play')
        if nowm_u in seen_urls:
            continue
        seen_urls.add(nowm_u)
        formats.append({
            'format_id': f'nowm-origin-{idx}',
            'url': nowm_u,
            'ext': 'mp4',
            'vcodec': 'h264',
            'acodec': 'aac',
            'width': width,
            'height': height,
            'quality': 25 - idx,
            'http_headers': {'User-Agent': MOBILE_UA, 'Referer': 'https://www.douyin.com/'},
        })

    # Explicit ratio endpoints via aweme.snssdk.com
    if uri and not str(uri).startswith('http'):
        for ratio, pref in [('1080p', 20), ('720p', 10)]:
            play_url = f'https://aweme.snssdk.com/aweme/v1/play/?video_id={uri}&ratio={ratio}&line=0'
            if play_url in seen_urls:
                continue
            seen_urls.add(play_url)
            formats.append({
                'format_id': f'nowm-{ratio}',
                'url': play_url,
                'ext': 'mp4',
                'vcodec': 'h264',
                'acodec': 'aac',
                'width': width if ratio == '1080p' else None,
                'height': height if ratio == '1080p' else 720,
                'quality': pref,
                'http_headers': {'User-Agent': MOBILE_UA, 'Referer': 'https://www.douyin.com/'},
            })

    images = item.get('images') or []
    if not formats and images:
        raise ExtractorError('该抖音作品为图文图集，暂不含单文件视频流', expected=True)
    if not formats:
        raise ExtractorError('未能提取到抖音无水印视频地址', expected=True)

    desc = (item.get('desc') or '').strip()
    author = item.get('author') or {}
    nickname = author.get('nickname') or '抖音用户'
    tags = [m.group(1) for m in re.finditer(r'#([^\s#@，。！？、；：,.!?;:]+)', desc)]
    body = re.sub(r'(?:https?://\S+|#[^\s#@，。！？、；：,.!?;:]+|@[^\s#@，。！？、；：,.!?;:]+)', ' ', desc)
    body = re.sub(r'\s+', ' ', body).strip(' ，,。！？!?；;：:｜|-~')
    if not body and tags:
        short_title = '·'.join(tags)[:20].rstrip('·')
    elif len(body) <= 20:
        short_title = body
    else:
        clauses = [c.strip(' ，,。！？!?；;：:｜|-~') for c in re.split(r'[，,。！？!?；;：:｜|\n\r]+', body) if c.strip()]
        first = clauses[0] if clauses else body
        short_title = first[:20]
    title = short_title if short_title else f'{nickname}_{aweme_id}'

    thumbs = []
    for cover_key in ('origin_cover', 'cover', 'dynamic_cover'):
        for t_url in traverse_obj(video, (cover_key, 'url_list', {list})) or []:
            thumbs.append({'url': t_url})

    stats = item.get('statistics') or {}
    return {
        'id': aweme_id,
        'title': title,
        'description': desc,
        'uploader': nickname,
        'uploader_id': author.get('unique_id') or author.get('short_id'),
        'duration': duration,
        'thumbnails': thumbs,
        'formats': formats,
        'view_count': int_or_none(stats.get('play_count')),
        'like_count': int_or_none(stats.get('digg_count')),
        'comment_count': int_or_none(stats.get('comment_count')),
        'repost_count': int_or_none(stats.get('share_count')),
        'webpage_url': f'https://www.douyin.com/video/{aweme_id}',
        'extractor_key': 'Douyin',
        'extractor': 'Douyin',
    }


class DouyinNowmPluginIE(_BuiltinDouyinIE, plugin_name='nowm'):
    def _real_extract(self, url):
        try:
            cookies = self._get_cookies('https://www.douyin.com')
            if cookies.get('sessionid') or cookies.get('sessionid_ss'):
                return super()._real_extract(url)
        except ExtractorError:
            pass
        aweme_id = _extract_douyin_aweme_id(self, url)
        return _extract_douyin_mobile_nowm(self, aweme_id)


class DouyinSharePluginIE(InfoExtractor):
    IE_NAME = 'douyin:share'
    IE_DESC = 'Douyin short links, modal_id links, and iesdouyin share links'
    _VALID_URL = (
        r'https?://(?:'
        r'v\.douyin\.com/[A-Za-z0-9_-]+/?|'
        r'(?:www\.)?douyin\.com/note/[0-9]+|'
        r'(?:www\.)?douyin\.com/[^\s#]*?[?&]modal_id=[0-9]+|'
        r'(?:www\.)?iesdouyin\.com/share/(?:video|note|slides)/[0-9]+'
        r')'
    )

    def _real_extract(self, url):
        aweme_id = _extract_douyin_aweme_id(self, url)
        return _extract_douyin_mobile_nowm(self, aweme_id)
