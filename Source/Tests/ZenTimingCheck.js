const fs=require('fs'),vm=require('vm'),assert=require('assert')
const item={currentTime:12,duration:200,paused:false,readyState:4,playbackRate:1}
let track,events={}
const context={crypto:require('crypto'),URLSearchParams,location:{search:'?v=123'},document:{querySelectorAll:()=>[item],querySelector:()=>null,addEventListener:(e,cb)=>events[e]=cb},window:{wrappedJSObject:{navigator:{mediaSession:{metadata:{title:'Title',artist:'Artist'}}}}},browser:{runtime:{sendMessage:m=>{track=m.track;return Promise.resolve(true)}}},setTimeout(){},clearTimeout(){}}
vm.runInNewContext(fs.readFileSync('Zen-Extension/playback.js','utf8'),context)
assert(track.playing&&track.sampledAt>0)
item.readyState=2;events.waiting();assert(!track.playing)
item.readyState=4;events.playing();assert(track.playing)
item.seeking=true;events.seeking();assert(!track.playing)
item.seeking=false;item.currentTime=40;events.seeked();assert(track.playing&&track.position===40)
console.log('Zen buffering, seek and resume passed')
