# The endlessly changing Fluxer deployment

~~Apparently old deployment was discontinued so I guess it is time for running everything in a single container.~~

My ambitions have peaked yet again. Can somebody explain why the hell you can't modify Caddyfile on fluxerd / monolith deployments? Nuisance. Needed to throw up everything from scratch again, delve a bit in source code as some errors and envs aren't documented at all when all I could have done was mount my certs, my custom Caddyfile and moved on. smh.

non-monolith containers are still updated so I'll just do it like this.

Backend.Caddyfile and Frontend.Caddyfile are an experiment that I'm running, `HTTP/3` (QUIC/UDP) backend<--->frontend connection instead of traditional `HTTP1.1` which is TCP and also no `encode` because that was very expensive to do on this crappy Intel. Seems to be a bit faster for me on WireGuard tunnel now. Need to proxy /gateway seperately since Caddyfile routes it weird and it hits global handle route on the Caddyfile instead of the gateway. Know why that happens I'm just too tired to think straight.

Anyway, it's kinda crazy how all deployments essentially amount to running some shell-script-in-a-binary program. Sure it is easier but not quite my tempo.
