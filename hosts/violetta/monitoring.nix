# Host metrics (CPU, memory, disk, filesystem, network, load, paging) to the
# SigNoz stack on logs.simply-legal.ai, the same set the Dieter and Klaus
# hosts send, so violetta shows up next to them under Infrastructure → Hosts.
# Metrics only: no logs (agentnet logs request parameters, which can carry
# client data) and no traces.
{ pkgs, ... }:
{
  services.opentelemetry-collector = {
    enable = true;
    package = pkgs.opentelemetry-collector-contrib;
    settings = {
      receivers.hostmetrics = {
        collection_interval = "30s";
        scrapers = {
          cpu.metrics."system.cpu.utilization".enabled = true;
          memory.metrics."system.memory.utilization".enabled = true;
          disk = { };
          filesystem.metrics."system.filesystem.utilization".enabled = true;
          network = { };
          load = { };
          paging = { };
        };
      };

      processors = {
        batch = {
          send_batch_size = 10000;
          timeout = "10s";
        };
        resource.attributes = [
          { key = "host.name"; value = "violetta"; action = "upsert"; }
          { key = "os.type"; value = "linux"; action = "upsert"; }
          { key = "service.name"; value = "ultraviolet"; action = "upsert"; }
          { key = "deployment.environment"; value = "production"; action = "upsert"; }
        ];
      };

      # TLS is terminated by Caddy on the SigNoz host; no auth on the ingest.
      exporters.otlp.endpoint = "logs.simply-legal.ai:4317";

      service = {
        telemetry.logs.level = "warn";
        # its own metrics endpoint would bind 127.0.0.1:8888, which Jitsi
        # already holds on this host; we do not need them
        telemetry.metrics.level = "none";
        pipelines.metrics = {
          receivers = [ "hostmetrics" ];
          processors = [ "resource" "batch" ];
          exporters = [ "otlp" ];
        };
      };
    };
  };
}
