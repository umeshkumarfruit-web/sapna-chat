# Audio and video calls: completion report

**Status: built and tested with two real WebRTC devices in one browser on one computer. Not yet tested between two people on different networks, or on a real phone.**

## Features

Audio and video calls between friends, with up to four people since version 5.3: ringing, answer, decline, busy, no answer, mute, camera on and off, front and back camera, speaker on phones, reconnecting after a gap, using the app during a call, and a real call history.

## Tests

| Part | Result |
|---|---|
| Database, PostgreSQL 18, with stand-ins for Supabase's schemas | 324 checks pass, 54 of them new |
| Two phones in memory | 13 tests: ring, answer, decline, no answer, lost signals, broken connection, blocked microphone and more |
| Four phones in memory | 5 tests: adding people to audio and video calls, declining, leaving and coming back, someone busy, one lost connection |
| Four WebRTC devices in one Chrome with a test camera and microphone | All twelve ends connected, with sound and 640 pixel wide pictures, also after one left and came back and after the first caller left |
| Real WebRTC in Chrome with a test camera and microphone | Audio and video connected. Sound and 640x480 pictures arrived on both sides until hanging up |

**Not tested:** Supabase Realtime carrying the call signals between two real accounts, different networks, real cameras, iOS, and Android beyond the build.

Limits and costs are in [README.md](README.md#calls).
