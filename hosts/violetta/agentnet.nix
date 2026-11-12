# agentnet on app.ultraviolet.law: the service from the agentnet flake,
# behind nginx (TLS via ACME). No basic auth: agentnet has its own login
# (Zitadel) and clients reach the client portal directly.
{ agentnet, config, ... }:
let
  host = "app.ultraviolet.law";
in
{
  imports = [ agentnet.nixosModules.default ];

  services.agentnet = {
    enable = true;
    inherit host;
    # DATABASE_URL, SECRET_KEY_BASE, BIFROST_API_KEY, TOKEN_KEY,
    # ZITADEL_ISSUER/_PAT/_ORG_ID, MJ_APIKEY_PUBLIC/_PRIVATE,
    # MAIL_FROM_EMAIL/_NAME, PUBLIC_BASE_URL
    environmentFile = "/etc/agentnet/env";
    # firms' own client portal addresses (CNAME to portal.ultraviolet.law):
    # nginx answers other hostnames with certificates fetched on demand
    portalDomains = {
      enable = true;
      target = "portal.ultraviolet.law";
    };
    # the legal knowledge base for search_law and read_law_document
    # (approved 2026-11-08, ultraviolet's image 2026-11-12): kbserver with its
    # index as a container on 127.0.0.1:8091, pinned by its digest; ~1.1 GB
    # to pull, ~2 GB on disk, during an update briefly two. Two files by hand,
    # outside the Nix store: /etc/agentnet/kb-env with EMBEDDING_API_KEY=…
    # (OpenAI, embeds the agents' queries) and /etc/agentnet/ghcr-token, a
    # GitHub token with read:packages for simply-legal's private package.
    # registryUser: the GitHub user of that token – left empty until it
    # exists, the module refuses to build without it
    knowledgebase = {
      enable = true;
      image = "ghcr.io/simply-legal/kbservice/kb-ultraviolet:2026-11-12@sha256:1f991a0f40de036f08b3dace7b592ebbcb0f1dc66725a8c2bac85694b187fa2c";
      environmentFile = "/etc/agentnet/kb-env";
      registryUser = "";
      registryTokenFile = "/etc/agentnet/ghcr-token";
    };
  };

  services.nginx.virtualHosts.${host} = {
    enableACME = true;
    forceSSL = true;
    locations."/" = {
      proxyPass = "http://127.0.0.1:${toString config.services.agentnet.port}";
      # LiveView runs over a websocket
      proxyWebsockets = true;
      # X-Forwarded-Proto: the app's force_ssl trusts it; without it every
      # proxied request looks like plain http and gets redirected forever
      recommendedProxySettings = true;
    };
  };
}
