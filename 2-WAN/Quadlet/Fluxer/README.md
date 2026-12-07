# The endlessly changing Fluxer deployment

Apparently old deployment was discontinued so I guess it is time for running everything in a single container.

All things considered, this is way easier to deploy and maintain without containers randomly crashing for no real reason.

They also now document bare-metal installation and normal Docker/Podman with even a Quadlet configuration so it's a huge `+` from me personally.

## Differences

- Garage S3 is used instead of SeaweedFS
- Meilisearch, Postgres, Valkey, LiveKit are ran as separate containers

Garage is not 100% compatible with S3 but it seems to work for *most* of Fluxer functions. You can see the compatibility [on Garage documentation site](https://garagehq.deuxfleurs.fr/documentation/reference-manual/s3-compatibility/).

I will probably assume and say that Fluxer's media expiry will not work with Garage. However Garage has a native WebUI now so you can just go in there and manage bucket contents yourself.

## Migrating from SeaweedFS to Garage

Soon on my blog.

### Smoll troubleshooting

`err=S3 request failed: 403 Forbidden` after migration

Modify `secrets.env` in Fluxer's data directory and change `FLUXER_S3_ACCESS_KEY` to your garage API key ID.

You can get API key ID by running following command.

```bash
podman exec fluxer-garage /garage key list
```
