using System;
using System.Collections.Generic;
using System.IO;
using System.Reflection;
using System.Text.Json;
using System.Text.RegularExpressions;
using System.Threading;
using LibreNMS.WindowsAgent.Core;
using LibreNMS.WindowsAgent.Service.Collectors;

namespace LibreNMS.WindowsAgent.Tests
{
    internal static class AgentMetadataContract
    {
        private static Dictionary<string, string> Build()
        {
            var config = new AgentConfig();
            var context = new AgentContext(config, @"C:\ProgramData\LibreNMS\Windows Agent\agent-config.json",
                DateTimeOffset.Parse("2026-11-30T20:00:00.1234567+00:00"), "agent-a.example.test");
            var sections = new AgentMetadataCollector().CollectAsync(context, CancellationToken.None).GetAwaiter().GetResult();
            var server = new AgentServer(config, () => context,
                new CollectorRunner(Array.Empty<IAgentCollector>(), NullAgentLogger.Instance),
                new CheckmkRenderer(), NullAgentLogger.Instance);
            var warming = (string)typeof(AgentServer).GetMethod("BuildCacheWarmingOutput", BindingFlags.Instance | BindingFlags.NonPublic).Invoke(server, null);
            return new Dictionary<string, string> { ["metadata_header"] = sections[0].Lines[0], ["cache_warming_payload"] = warming };
        }

        public static void Verify()
        {
            var contract = Build();
            if (!contract["metadata_header"].Contains("protocol=checkmk_tcp")
                || !contract["metadata_header"].Contains("utc=2026-11-30T20:00:00.1234567+00:00")
                || !contract["cache_warming_payload"].Contains("version=cache_warming protocol=checkmk_tcp"))
                throw new InvalidOperationException("Actual collector/server wire contract changed; regenerate overlay contract fixtures.");
            var fixture = JsonSerializer.Deserialize<Dictionary<string, string>>(File.ReadAllText(
                Path.Combine(AppContext.BaseDirectory, "fixtures", "agent-metadata-contract.json")));
            foreach (var key in new[] { "version", "protocol", "host", "utc" })
            {
                string Value(string header) => Regex.Match(header, @"(?:^|\s)" + key + @"=(\S+)").Groups[1].Value;
                if (Value(fixture["metadata_header"]) != Value(contract["metadata_header"]))
                    throw new InvalidOperationException("Overlay fixture differs from the actual collector: " + key);
            }
            if (!fixture["cache_warming_payload"].Contains("version=cache_warming protocol=checkmk_tcp"))
                throw new InvalidOperationException("Overlay warming fixture differs from the actual server.");
        }

        public static void Export(string path)
        {
            File.WriteAllText(path, JsonSerializer.Serialize(Build(), new JsonSerializerOptions { WriteIndented = true }));
        }
    }
}
