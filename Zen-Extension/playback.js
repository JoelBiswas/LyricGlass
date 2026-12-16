const session = crypto.randomUUID();
let hadTrack = false;

function readTrack() {
    const media = Array.from(document.querySelectorAll('video, audio')).filter(item =>
        !item.ended && Number.isFinite(item.duration) && item.duration > 0 &&
        Number.isFinite(item.currentTime));
    const item = media.find(item => !item.paused) ?? media.find(item => item.currentTime > 0);
    if (!item || document.querySelector('#movie_player.ad-showing')) return null;

    // The site sets metadata in its own JavaScript world. Read only the string fields.
    let metadata = {};
    try {
        const pageMetadata = window.wrappedJSObject.navigator.mediaSession?.metadata;
        metadata.artwork = pageMetadata?.artwork?.at(-1)?.src;
        for (const key of ['title', 'artist', 'album']) {
            if (typeof pageMetadata?.[key] === 'string') metadata[key] = pageMetadata[key];
        }
    } catch {
        // The player bar still provides the title and artist when metadata is unavailable.
    }
    const bar = document.querySelector('ytmusic-player-bar');
    const title = (metadata.title || bar?.querySelector('.title')?.textContent || '').trim();
    const artist = (metadata.artist || bar?.querySelector('.byline a')?.textContent || '').trim();
    if (!title || !artist) return null;

    return {
        id: new URLSearchParams(location.search).get('v') || title,
        title, artist, album: metadata.album || '',
        artwork: metadata.artwork || bar?.querySelector("img")?.src,
        duration: item.duration, position: item.currentTime, sampledAt: Date.now(), playing: !item.paused && !item.seeking && item.readyState >= 3, rate: item.playbackRate
    };
}

let timer;
let connected = true;
let revision = 0;
function publish() {
    clearTimeout(timer);
    const track = readTrack();
    const id = ++revision;
    if (track || hadTrack) {
        hadTrack = Boolean(track);
        browser.runtime.sendMessage({session, track}).then(ok => {
            if (revision === id) connected = Boolean(ok);
        }, () => {
            if (revision === id) connected = false;
        });
    }
    timer = setTimeout(publish, !connected ? 3500 : track?.playing ? 700 : 2200);
}

publish();
document.addEventListener('playing', publish, true);
document.addEventListener('ratechange', publish, true);
document.addEventListener('pause', publish, true);
document.addEventListener('seeked', publish, true);
document.addEventListener('ended', publish, true);

document.addEventListener('waiting', publish, true);
document.addEventListener('seeking', publish, true);
