const endpoint = 'http://127.0.0.1:39427/playback';

browser.runtime.onMessage.addListener((message, sender) => {
    if (!sender.url?.startsWith('https://music.youtube.com/') || sender.frameId !== 0) return;
    return fetch(endpoint, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', 'X-LyricGlass': '1' },
        body: JSON.stringify(message),
        credentials: 'omit',
        redirect: 'error'
    }).then(response => response.ok, () => false);
});
