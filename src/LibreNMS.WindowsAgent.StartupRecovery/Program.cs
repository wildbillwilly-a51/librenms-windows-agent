using System;
using System.ComponentModel;
using System.Diagnostics.Eventing.Reader;
using System.IO;
using System.Runtime.InteropServices;
using System.Security.AccessControl;
using System.Security.Principal;
using System.Threading;
using System.Xml;
using Microsoft.Win32;

namespace LibreNMS.WindowsAgent.StartupRecovery
{
    // A short-lived, MSI-owned task action. No collectors, listeners, shell,
    // downloaded commands, or arguments taken from event payloads.
    internal static class Program
    {
        private const string ServiceName = "LibreNMSWindowsAgent";
        private const string ServiceKey = @"SYSTEM\CurrentControlSet\Services\LibreNMSWindowsAgent";
        private const string Folder = @"\LibreNMS";
        private const string TaskName = "Windows Agent Startup Recovery";
        private const string Owner = "LibreNMS Windows Agent bounded startup recovery v1";
        private const string OwnerPrefix = "LibreNMS Windows Agent bounded startup recovery v";
        private const string AdminAcl = "D:P(A;;FA;;;SY)(A;;FA;;;BA)";
        // A separate persistent namespace also avoids inheriting a volatile
        // ancestor created by an earlier experimental package's journal.
        private const string BackupRoot = @"SOFTWARE\LibreNMSWindowsAgent\InstallerTransactions";

        private static int Main(string[] args)
        {
            try
            {
                if (!WindowsIdentity.GetCurrent().IsSystem) return 10;
                if (args.Length == 1 && args[0] == "--recover") return Recover();
                if (args.Length < 2 || !Guid.TryParse(args[args.Length - 1], out var transaction))
                    throw new ArgumentException("An MSI transaction identity is required.");
                var key = BackupRoot + "\\" + transaction.ToString("D");
                if (args.Length == 3 && args[0] == "--install") Install(args[1], key);
                else if (args.Length == 2 && args[0] == "--remove") Remove(key);
                else if (args.Length == 2 && args[0] == "--rollback") Rollback(key);
                else if (args.Length == 2 && args[0] == "--forget") Forget(key);
                else throw new ArgumentException("Unknown recovery action.");
                return 0;
            }
            catch (Exception error)
            {
                Console.Error.WriteLine(error);
                try { System.Diagnostics.EventLog.WriteEntry(ServiceName, "Startup recovery action failed: " + error, System.Diagnostics.EventLogEntryType.Error, 1010); }
                catch { /* Preserve the original failure if event logging fails. */ }
                return 18;
            }
        }

        private static int Recover()
        {
            var security = new MutexSecurity();
            foreach (var sid in new[] { WellKnownSidType.LocalSystemSid, WellKnownSidType.BuiltinAdministratorsSid })
                security.AddAccessRule(new MutexAccessRule(new SecurityIdentifier(sid, null), MutexRights.FullControl, AccessControlType.Allow));
            using (var mutex = new Mutex(false, @"Global\LibreNMSWindowsAgentStartupRecovery", out _, security))
            {
                bool held;
                try { held = mutex.WaitOne(0); } catch (AbandonedMutexException) { held = true; }
                if (!held) return 16;
                try
                {
                    if (InstallerBusy()) return 11;
                    if (!AutoStopped()) return 12;
                    // SCM can report exit code zero after a never-connected
                    // process exits. Its current exit code is not a timeout test.
                    long failure;
                    DateTime failureUtc;
                    using (var last = Latest("*[System[Provider[@Name='Service Control Manager'] and (EventID=7000 or EventID=7036)] and EventData[Data[@Name='param1']='LibreNMSWindowsAgent' or Data[@Name='param1']='LibreNMS Windows Agent']]"))
                    {
                        if (last == null || last.Id != 7000 || !last.TimeCreated.HasValue) return 13;
                        var xml = new XmlDocument(); xml.LoadXml(last.ToXml());
                        var ns = new XmlNamespaceManager(xml.NameTable); ns.AddNamespace("e", "http://schemas.microsoft.com/win/2004/08/events/event");
                        if (xml.SelectSingleNode("/e:Event/e:EventData/e:Data[@Name='param2']", ns)?.InnerText != "%%1053") return 13;
                        failureUtc = last.TimeCreated.Value.ToUniversalTime();
                        if (!last.RecordId.HasValue) return 13;
                        var age = DateTime.UtcNow - failureUtc;
                        if (age < TimeSpan.FromSeconds(55)) return 17;
                        if (age > TimeSpan.FromMinutes(15)) return 13;
                        // Event 12 may have rolled out of System on a long-lived
                        // server. Monotonic uptime supplies the boot boundary.
                        if (age > TimeSpan.FromMilliseconds(GetTickCount64())) return 13;
                        failure = last.RecordId.Value;
                    }
                    using (var state = OpenState())
                    {
                        if (state == null) return 12;
                        if (failure <= Convert.ToInt64(state.GetValue("RegistrationRecord", 0L))) return 13;
                        if (Convert.ToInt64(state.GetValue("LastRecord", 0L)) >= failure) return 14;
                        var attempts = Convert.ToInt32(state.GetValue("Attempts", 0));
                        if (attempts >= 3) return 15;
                        if (InstallerBusy()) return 11;
                        if (!AutoStopped()) return 12;
                        state.SetValue("LastRecord", failure, RegistryValueKind.QWord);
                        state.SetValue("Attempts", attempts + 1, RegistryValueKind.DWord);
                        state.SetValue("LastAttemptUtc", DateTime.UtcNow.ToString("o"));
                        var manager = OpenSCManager(null, null, 1);
                        if (manager == IntPtr.Zero) throw new Win32Exception();
                        try
                        {
                            var service = OpenService(manager, ServiceName, 0x10);
                            if (service == IntPtr.Zero) throw new Win32Exception();
                            try
                            {
                                if (StartService(service, 0, IntPtr.Zero)) return 0;
                                var error = Marshal.GetLastWin32Error();
                                state.SetValue("LastStartError", error, RegistryValueKind.DWord);
                                // No loop: a subsequent, distinct 1053 event may
                                // schedule the next bounded attempt after 60 s.
                                return error == 1053 ? 20 : 21;
                            }
                            finally { CloseServiceHandle(service); }
                        }
                        finally { CloseServiceHandle(manager); }
                    }
                }
                finally { mutex.ReleaseMutex(); }
            }
        }

        private static EventRecord Latest(string xpath)
        {
            using (var reader = new EventLogReader(new EventLogQuery("System", PathType.LogName, xpath) { ReverseDirection = true }))
                return reader.ReadEvent();
        }

        private static RegistryKey OpenState()
        {
            // Never recreate a deleted service as an incidental volatile parent.
            using (var parent = Registry.LocalMachine.OpenSubKey(ServiceKey, true))
                return parent?.CreateSubKey("StartupRecovery", RegistryKeyPermissionCheck.ReadWriteSubTree, RegistryOptions.Volatile);
        }

        private static bool AutoStopped()
        {
            using (var key = Registry.LocalMachine.OpenSubKey(ServiceKey))
                if (key == null || Convert.ToInt32(key.GetValue("Start", -1)) != 2) return false;
            var manager = OpenSCManager(null, null, 1);
            if (manager == IntPtr.Zero) throw new Win32Exception();
            try
            {
                var service = OpenService(manager, ServiceName, 4);
                if (service == IntPtr.Zero) return false;
                try
                {
                    if (!QueryServiceStatusEx(service, 0, out var status, Marshal.SizeOf(typeof(Status)), out _)) throw new Win32Exception();
                    return status.CurrentState == 1 && status.ProcessId == 0;
                }
                finally { CloseServiceHandle(service); }
            }
            finally { CloseServiceHandle(manager); }
        }

        private static bool InstallerBusy()
        {
            try
            {
                using (var mutex = Mutex.OpenExisting(@"Global\_MSIExecute", MutexRights.Synchronize | MutexRights.Modify))
                {
                    bool held;
                    try { held = mutex.WaitOne(0); } catch (AbandonedMutexException) { held = true; }
                    if (!held) return true;
                    mutex.ReleaseMutex(); return false;
                }
            }
            catch (WaitHandleCannotBeOpenedException) { return false; }
            catch (UnauthorizedAccessException) { return true; }
        }

        private static dynamic Scheduler()
        {
            dynamic scheduler = Activator.CreateInstance(Type.GetTypeFromProgID("Schedule.Service", true));
            scheduler.Connect(); return scheduler;
        }

        private static dynamic GetFolder(dynamic scheduler, bool create)
        {
            try { return scheduler.GetFolder(Folder); }
            catch (Exception error) when (Missing(error))
            {
                return create ? scheduler.GetFolder("\\").CreateFolder(Folder.TrimStart('\\'), AdminAcl) : null;
            }
        }

        private static dynamic OwnedTask(dynamic folder)
        {
            if (folder == null) return null;
            dynamic task;
            try { task = folder.GetTask(TaskName); }
            catch (Exception error) when (Missing(error)) { return null; }
            var description = (string)task.Definition.RegistrationInfo.Description;
            if (description == null || !description.StartsWith(OwnerPrefix, StringComparison.Ordinal) ||
                !int.TryParse(description.Substring(OwnerPrefix.Length), out var version) || version < 1)
                throw new InvalidOperationException("Preserve an unrecognized task with the recovery name.");
            // A description is not an ownership boundary: ordinary accounts
            // can register their own tasks. Never replay such XML as SYSTEM
            // during an installer rollback, even if its description matches.
            var principal = task.Definition.Principal;
            var identity = (string)principal.UserId;
            var sid = identity != null && identity.StartsWith("S-", StringComparison.OrdinalIgnoreCase)
                ? new SecurityIdentifier(identity)
                : (SecurityIdentifier)new NTAccount(identity ?? "").Translate(typeof(SecurityIdentifier));
            if (!sid.IsWellKnown(WellKnownSidType.LocalSystemSid) || (int)principal.LogonType != 5)
                throw new InvalidOperationException("Preserve a recovery-name task with another execution identity.");
            var descriptor = new RawSecurityDescriptor((string)task.GetSecurityDescriptor(7));
            if (descriptor.Owner == null || !AdministratorOrSystem(descriptor.Owner) ||
                (descriptor.ControlFlags & ControlFlags.DiscretionaryAclProtected) == 0 ||
                descriptor.DiscretionaryAcl == null || descriptor.DiscretionaryAcl.Count != 2)
                throw new InvalidOperationException("Preserve a recovery-name task with another security policy.");
            bool system = false, administrators = false;
            foreach (GenericAce entry in descriptor.DiscretionaryAcl)
            {
                var ace = entry as CommonAce;
                if (ace == null || ace.IsCallback || ace.AceQualifier != AceQualifier.AccessAllowed ||
                    ace.AceFlags != AceFlags.None || ace.AccessMask != 0x1f01ff || !AdministratorOrSystem(ace.SecurityIdentifier))
                    throw new InvalidOperationException("Preserve a recovery-name task with another security policy.");
                system |= ace.SecurityIdentifier.IsWellKnown(WellKnownSidType.LocalSystemSid);
                administrators |= ace.SecurityIdentifier.IsWellKnown(WellKnownSidType.BuiltinAdministratorsSid);
            }
            if (!system || !administrators)
                throw new InvalidOperationException("Preserve a recovery-name task with another security policy.");
            return task;
        }

        private static bool AdministratorOrSystem(SecurityIdentifier sid) =>
            sid.IsWellKnown(WellKnownSidType.LocalSystemSid) || sid.IsWellKnown(WellKnownSidType.BuiltinAdministratorsSid);

        // COM HRESULTs can be translated into FileNotFoundException rather
        // than COMException by the CLR. Do not swallow access/other failures.
        private static bool Missing(Exception error) =>
            (uint)error.HResult == 0x80070002 || (uint)error.HResult == 0x80070003;

        private static void Snapshot(dynamic task, string key)
        {
            using (var existing = Registry.LocalMachine.OpenSubKey(key))
                if (existing != null) throw new InvalidOperationException("Preserve an unfinished recovery-task transaction.");
            // Transaction rollback outlives a boot if installation is
            // interrupted. Unlike the retry budget, this state must persist.
            // Do not expose a copy of the protected task definition through
            // the parent Software key's ordinary read permissions.
            var security = new RegistrySecurity();
            security.SetAccessRuleProtection(true, false);
            foreach (var sid in new[] { WellKnownSidType.LocalSystemSid, WellKnownSidType.BuiltinAdministratorsSid })
                security.AddAccessRule(new RegistryAccessRule(new SecurityIdentifier(sid, null), RegistryRights.FullControl,
                    InheritanceFlags.ContainerInherit, PropagationFlags.None, AccessControlType.Allow));
            using (var snapshot = Registry.LocalMachine.CreateSubKey(key, RegistryKeyPermissionCheck.ReadWriteSubTree, RegistryOptions.None, security))
            {
                snapshot.SetValue("Xml", task == null ? "" : (string)task.Xml);
                snapshot.SetValue("Ready", 1, RegistryValueKind.DWord);
            }
        }

        private static void Install(string directory, string key)
        {
            var path = Path.Combine(Path.GetFullPath(directory), "LibreNMS.WindowsAgent.StartupRecovery.exe");
            if (!File.Exists(path)) throw new FileNotFoundException("Installed recovery image missing.", path);
            dynamic scheduler = Scheduler(); dynamic folder = GetFolder(scheduler, true);
            Snapshot(OwnedTask(folder), key);
            // A newly installed/reapplied task must not act on an earlier
            // timeout, particularly after an explicit START_AGENT_SERVICE=0.
            // Keep the existing attempt counter; this is not a budget reset.
            using (var baseline = Latest("*"))
            using (var state = OpenState())
            {
                if (state == null) throw new InvalidOperationException("Service was removed during recovery registration.");
                if (baseline == null || !baseline.RecordId.HasValue) throw new InvalidOperationException("Cannot establish the recovery registration boundary.");
                state.SetValue("RegistrationRecord", baseline.RecordId.Value, RegistryValueKind.QWord);
            }
            dynamic definition = scheduler.NewTask(0);
            definition.RegistrationInfo.Description = Owner;
            definition.Principal.UserId = "SYSTEM";
            definition.Principal.LogonType = 5;
            definition.Principal.RunLevel = 1;
            definition.Settings.MultipleInstances = 2; // IgnoreNew
            definition.Settings.ExecutionTimeLimit = "PT2M";
            definition.Settings.DisallowStartIfOnBatteries = false;
            definition.Settings.StopIfGoingOnBatteries = false;
            definition.Settings.AllowDemandStart = false;
            definition.Settings.StartWhenAvailable = true;
            definition.Settings.Enabled = true;
            dynamic trigger = definition.Triggers.Create(0);
            // SCM has emitted both the internal and display name in native
            // timeout events. Do not assume one spelling across installations.
            trigger.Subscription = "<QueryList><Query Id='0' Path='System'><Select Path='System'>*[System[Provider[@Name='Service Control Manager'] and EventID=7000] and EventData[(Data[@Name='param1']='LibreNMSWindowsAgent' or Data[@Name='param1']='LibreNMS Windows Agent') and Data[@Name='param2']='%%1053']]</Select></Query></QueryList>";
            trigger.Enabled = true;
            trigger.Delay = "PT60S";
            ConfigureDeferral(trigger);
            dynamic boot = definition.Triggers.Create(8); boot.Delay = "PT2M";
            boot.Enabled = true;
            ConfigureDeferral(boot);
            dynamic action = definition.Actions.Create(0);
            action.Path = path; action.Arguments = "--recover";
            folder.RegisterTaskDefinition(TaskName, definition, 22, "SYSTEM", null, 5, AdminAcl);
        }

        private static void ConfigureDeferral(dynamic trigger)
        {
            // A busy MSI, a recent event or a brief event-log delay must not
            // permanently consume the only observation. These are eligibility
            // checks, not service attempts; the independent cap remains three.
            trigger.Repetition.Interval = "PT2M";
            trigger.Repetition.Duration = "PT10M";
            trigger.Repetition.StopAtDurationEnd = false;
        }

        private static void Remove(string key)
        {
            dynamic folder = GetFolder(Scheduler(), false);
            dynamic task = OwnedTask(folder); Snapshot(task, key);
            if (task != null) folder.DeleteTask(TaskName, 0);
        }

        private static void Rollback(string key)
        {
            using (var snapshot = Registry.LocalMachine.OpenSubKey(key))
            {
                if (snapshot == null) { CleanupFolder(); return; }
                if (Convert.ToInt32(snapshot.GetValue("Ready", 0)) == 1)
                {
                    var xml = (string)snapshot.GetValue("Xml", "");
                    dynamic folder = GetFolder(Scheduler(), xml.Length > 0);
                    dynamic task = OwnedTask(folder);
                    if (xml.Length > 0) folder.RegisterTask(TaskName, xml, 22, "SYSTEM", null, 5, AdminAcl);
                    else if (task != null) folder.DeleteTask(TaskName, 0);
                }
            }
            Forget(key);
        }

        private static void Forget(string key)
        {
            Registry.LocalMachine.DeleteSubKeyTree(key, false);
            using (var root = Registry.LocalMachine.OpenSubKey(BackupRoot))
                if (root != null && root.SubKeyCount == 0) Registry.LocalMachine.DeleteSubKey(BackupRoot, false);
            CleanupFolder();
        }

        private static void CleanupFolder()
        {
            dynamic scheduler = Scheduler(); dynamic folder = GetFolder(scheduler, false);
            if (folder != null && folder.GetTasks(1).Count == 0 && folder.GetFolders(0).Count == 0)
            {
                try { scheduler.GetFolder("\\").DeleteFolder(Folder.TrimStart('\\'), 0); }
                catch (Exception error) when ((uint)error.HResult == 0x80070091) { /* Preserve a concurrent folder user. */ }
            }
        }

        [StructLayout(LayoutKind.Sequential)] private struct Status
        {
            public int ServiceType, CurrentState, ControlsAccepted, Win32ExitCode, ServiceSpecificExitCode, CheckPoint, WaitHint, ProcessId, ServiceFlags;
        }
        [DllImport("advapi32.dll", CharSet = CharSet.Unicode, SetLastError = true)] private static extern IntPtr OpenSCManager(string machine, string database, int access);
        [DllImport("advapi32.dll", CharSet = CharSet.Unicode, SetLastError = true)] private static extern IntPtr OpenService(IntPtr manager, string name, int access);
        [DllImport("advapi32.dll", SetLastError = true)] private static extern bool QueryServiceStatusEx(IntPtr service, int level, out Status status, int size, out int needed);
        [DllImport("advapi32.dll", CharSet = CharSet.Unicode, SetLastError = true)] private static extern bool StartService(IntPtr service, int count, IntPtr arguments);
        [DllImport("advapi32.dll")] private static extern bool CloseServiceHandle(IntPtr handle);
        [DllImport("kernel32.dll")] private static extern ulong GetTickCount64();
    }
}
