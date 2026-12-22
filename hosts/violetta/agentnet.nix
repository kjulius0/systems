# agentnet on app.simply-legal.ai (app.ultraviolet.law before the rebranding of
# 2026-12, which still answers): the service from the agentnet flake, behind
# nginx (TLS via ACME). No basic auth: agentnet has its own login
# (Zitadel) and clients reach the client portal directly.
{ agentnet, config, ... }:
let
  host = "app.simply-legal.ai";
  # the address before the rebranding (agentnet's design/REBRANDING-SIMPLY-LEGAL.md
  # D1): pages there move to the same path at host, links in old mails and the
  # dictation app's API keep working
  oldHosts = [ "app.ultraviolet.law" ];
in
{
  imports = [ agentnet.nixosModules.default ];

  services.agentnet = {
    enable = true;
    inherit host oldHosts;
    # DATABASE_URL, SECRET_KEY_BASE, BIFROST_API_KEY, TOKEN_KEY,
    # ZITADEL_ISSUER/_PAT/_ORG_ID, MJ_APIKEY_PUBLIC/_PRIVATE,
    # MAIL_FROM_EMAIL/_NAME, PUBLIC_BASE_URL
    environmentFile = "/etc/agentnet/env";
    # the app on a Unix socket only nginx reaches, not on 127.0.0.1:4000: the
    # agents' sandboxes share the server's network and reached the port past
    # nginx, with any X-Real-IP (agentnet pentest 2026-12, 1b-F1; accepted on
    # the test VM in Welle 6). The vhost below proxies to `upstream`
    socket = true;
    # speech input in the text fields: heidi's speech server, through the
    # tunnel of ./speech-tunnel.nix
    speech.url = "http://127.0.0.1:18000/v1";
    # firms' own client portal addresses (CNAME to portal.simply-legal.ai; those
    # to portal.ultraviolet.law stay valid, D2): nginx answers other hostnames
    # with certificates fetched on demand
    portalDomains = {
      enable = true;
      target = "portal.simply-legal.ai";
    };
    # the legal knowledge base for search_law and read_law_document, and for
    # search_practice and read_practice_document (approved 2026-11-08, image
    # 2026-11-27 approved 2026-12-22: all fields of law with the Bundestag's
    # bills and the BGH's criminal senates since 1950, 337,800 documents,
    # Klotzkette's practice guides, the textbooks as internal knowledge; from
    # 02.12. to 22.12. the smaller 2026-12-02 without both, while the disk had
    # 50 GB): kbserver with its index as a container, pinned by its digest, on
    # a Unix socket in /run/agentnet-kb-socket instead of 127.0.0.1:8091 – the
    # agents' sandboxes share the server's network, a port would be theirs too
    # (agentnet's design/SANDBOX-NETZ.md, SN1); ~11 GB to pull, ~19 GB on
    # disk, a pull ~30 GB at its peak while the old image stays; the old one
    # is not removed by itself (`podman rmi` after the switch). Two files
    # by hand, outside the Nix store: /etc/agentnet/kb-env with EMBEDDING_API_KEY=…
    # (a bifrost virtual key that may use OpenAI's text-embedding-3-large;
    # embeds the agents' queries through bifrost, not OpenAI's own API) and
    # /etc/agentnet/ghcr-token, a
    # GitHub token with read:packages for simply-legal's private package.
    # registryUser: the GitHub user of that token (a classic token
    # "violetta-ghcr-pull", read:packages only, no expiry, 2026-12-01)
    knowledgebase = {
      enable = true;
      image = "ghcr.io/simply-legal/kbservice/kb-ultraviolet:2026-11-27@sha256:e4dd4cf0283ce1328d31ffb90b1d476a8b498e85e2379f8cf56af44b1c935bb7";
      socket = true;
      # the embeddings through the model gateway bifrost (OpenRouter behind
      # it), the same vectors as OpenAI's own API, so the index stays valid
      embeddingUrl = "https://logs.simply-legal.ai:8556/v1";
      embeddingApiModel = "openrouter/openai/text-embedding-3-large";
      environmentFile = "/etc/agentnet/kb-env";
      registryUser = "workmh155";
      registryTokenFile = "/etc/agentnet/ghcr-token";
    };
  };

  # the access log without what stands behind the "?" of an address: a firm's
  # phone software opens /anruf?nummer=<the caller's number> (agentnet's
  # design/TELEFONIE.md TE7), the number would stand in the request and in the
  # referer of the page's files. For every host of this nginx, otherwise the
  # default ("combined") format in the default file
  services.nginx.commonHttpConfig = ''
    map $request_uri $logged_path { "~^(?<logged_path_part>[^?]*)" $logged_path_part; }
    map $http_referer $logged_referer { default "-"; "~^(?<logged_referer_part>[^?]+)" $logged_referer_part; }
    log_format without_query '$remote_addr - $remote_user [$time_local] "$request_method $logged_path $server_protocol" $status $body_bytes_sent "$logged_referer" "$http_user_agent"';
    access_log /var/log/nginx/access.log without_query;
  '';

  services.nginx.virtualHosts.${host} = {
    # one certificate for both names
    serverAliases = oldHosts;
    enableACME = true;
    forceSSL = true;
    locations."/" = {
      proxyPass = config.services.agentnet.upstream;
      # LiveView runs over a websocket
      proxyWebsockets = true;
      # X-Forwarded-Proto: the app's force_ssl trusts it; without it every
      # proxied request looks like plain http and gets redirected forever
      recommendedProxySettings = true;
    };
  };
}
