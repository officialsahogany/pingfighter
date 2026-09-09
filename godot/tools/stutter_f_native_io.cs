// Process logical read/write bytes: no WMI, PDH, PerformanceCounter or disk scan.
using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Threading;
using System.Threading.Tasks;

namespace StutterF {
    public sealed class IoRow {
        public string Name;
        public int IDProcess;
        public long CreationFileTime;
        public ulong ReadDelta, WriteDelta;
        public double IntervalSeconds, IODataBytesPersec;
    }

    public static class NativeIo {
        [StructLayout(LayoutKind.Sequential)]
        public struct IoCounters {
            public ulong ReadOperations, WriteOperations, OtherOperations;
            public ulong ReadBytes, WriteBytes, OtherBytes;
        }
        [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)]
        struct ProcessEntry {
            public uint Size, Usage, Pid;
            public UIntPtr DefaultHeap;
            public uint Module, Threads, ParentPid;
            public int Priority;
            public uint Flags;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst=260)] public string Exe;
        }
        [DllImport("kernel32.dll", SetLastError=true)]
        static extern IntPtr CreateToolhelp32Snapshot(uint flags, uint pid);
        [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)]
        static extern bool Process32FirstW(IntPtr snapshot, ref ProcessEntry entry);
        [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)]
        static extern bool Process32NextW(IntPtr snapshot, ref ProcessEntry entry);
        [DllImport("kernel32.dll", SetLastError=true)]
        static extern IntPtr OpenProcess(uint access, bool inherit, int pid);
        [DllImport("kernel32.dll", SetLastError=true)]
        static extern bool GetProcessIoCounters(IntPtr process, out IoCounters counters);
        [DllImport("kernel32.dll", SetLastError=true)]
        static extern bool GetProcessTimes(IntPtr process, out long creation, out long exit, out long kernel, out long user);
        [DllImport("kernel32.dll", SetLastError=true)]
        static extern bool CloseHandle(IntPtr handle);

        // Public for the native-failure seal: an invalid handle must fail here,
        // then traverse the same exception/budget handling as a real query.
        public static IoCounters ReadCounters(IntPtr handle) {
            IoCounters result;
            if (!GetProcessIoCounters(handle, out result))
                throw new Win32Exception(Marshal.GetLastWin32Error(), "GetProcessIoCounters failed");
            return result;
        }

        static Dictionary<int,string> EnumerateGit() {
            var output = new Dictionary<int,string>();
            IntPtr snapshot = CreateToolhelp32Snapshot(2, 0);
            if (snapshot == new IntPtr(-1))
                throw new Win32Exception(Marshal.GetLastWin32Error(), "Process snapshot failed");
            try {
                var entry = new ProcessEntry();
                entry.Size = (uint)Marshal.SizeOf(typeof(ProcessEntry));
                if (!Process32FirstW(snapshot, ref entry))
                    throw new Win32Exception(Marshal.GetLastWin32Error(), "Process enumeration failed");
                do {
                    if (String.Equals(entry.Exe, "git.exe", StringComparison.OrdinalIgnoreCase))
                        output.Add((int)entry.Pid, "git");
                    else if (String.Equals(entry.Exe, "git-lfs.exe", StringComparison.OrdinalIgnoreCase))
                        output.Add((int)entry.Pid, "git-lfs");
                } while (Process32NextW(snapshot, ref entry));
                int last = Marshal.GetLastWin32Error();
                if (last != 18) throw new Win32Exception(last, "Process enumeration incomplete");
            } finally { CloseHandle(snapshot); }
            return output;
        }

        sealed class Point : IDisposable {
            public IntPtr Handle;
            public string Name;
            public int Pid;
            public long Creation, Tick;
            public IoCounters Counters;
            public void Dispose() { if (Handle != IntPtr.Zero) { CloseHandle(Handle); Handle=IntPtr.Zero; } }
        }
        static Point OpenPoint(int pid, string name) {
            var point = new Point { Pid=pid, Name=name };
            point.Handle=OpenProcess(0x1000, false, pid);
            if (point.Handle==IntPtr.Zero) {
                int error=Marshal.GetLastWin32Error();
                // A process that disappeared between enumeration and open is
                // ordinary churn. A still-enumerated unreadable Git is RED.
                if (error==87 && !EnumerateGit().ContainsKey(pid)) return null;
                throw new Win32Exception(error, "Cannot open Git process "+pid);
            }
            try {
                long exit, kernel, user;
                if (!GetProcessTimes(point.Handle, out point.Creation, out exit, out kernel, out user))
                    throw new Win32Exception(Marshal.GetLastWin32Error(), "Cannot identify Git process "+pid);
                point.Counters=ReadCounters(point.Handle);
                point.Tick=Stopwatch.GetTimestamp();
                return point;
            } catch { point.Dispose(); throw; }
        }

        public static IoRow Difference(string name, int pid, long creation, IoCounters before, IoCounters after, double seconds) {
            if (pid<=0 || seconds<=0 || Double.IsNaN(seconds) || Double.IsInfinity(seconds))
                throw new InvalidOperationException("Invalid native IO sampling interval/identity");
            if (after.ReadBytes<before.ReadBytes || after.WriteBytes<before.WriteBytes)
                throw new InvalidOperationException("Native IO counter moved backwards");
            ulong read=after.ReadBytes-before.ReadBytes, write=after.WriteBytes-before.WriteBytes;
            return new IoRow { Name=name, IDProcess=pid, CreationFileTime=creation,
                ReadDelta=read, WriteDelta=write, IntervalSeconds=seconds,
                IODataBytesPersec=((double)read+(double)write)/seconds };
        }

        static IoRow[] Collect(CancellationToken cancellation) {
            var points=new Dictionary<int,Point>();
            long beginUtc=DateTime.UtcNow.ToFileTimeUtc();
            try {
                foreach (var item in EnumerateGit()) {
                    cancellation.ThrowIfCancellationRequested();
                    var point=OpenPoint(item.Key,item.Value);
                    if (point!=null) points.Add(item.Key,point);
                }
                if (cancellation.WaitHandle.WaitOne(1000)) cancellation.ThrowIfCancellationRequested();
                var rows=new List<IoRow>();
                // Retained handles identify the original process and allow its
                // final counters to be read even if it exits during the window.
                foreach (var point in points.Values) {
                    cancellation.ThrowIfCancellationRequested();
                    var after=ReadCounters(point.Handle);
                    double seconds=(Stopwatch.GetTimestamp()-point.Tick)/(double)Stopwatch.Frequency;
                    rows.Add(Difference(point.Name,point.Pid,point.Creation,point.Counters,after,seconds));
                }
                foreach (var item in EnumerateGit()) {
                    cancellation.ThrowIfCancellationRequested();
                    if (points.ContainsKey(item.Key)) continue; // Original handle prevents PID reuse.
                    using (var point=OpenPoint(item.Key,item.Value)) {
                        if (point==null) continue;
                        if (point.Creation<beginUtc)
                            throw new InvalidOperationException("Existing Git has no sampling baseline: "+point.Pid);
                        double seconds=(DateTime.UtcNow.ToFileTimeUtc()-point.Creation)/10000000.0;
                        rows.Add(Difference(point.Name,point.Pid,point.Creation,new IoCounters(),point.Counters,seconds));
                    }
                }
                return rows.ToArray();
            } finally { foreach (var point in points.Values) point.Dispose(); }
        }

        static readonly object Sync=new object();
        static Task<IoRow[]> pending;
        public static IoRow[] Sample(int remainingMilliseconds) { return Run(Collect,remainingMilliseconds); }
        // The tests provide native-error and delayed collectors here, not an
        // already-fabricated Boolean decision or a production environment flag.
        public static IoRow[] Run(Func<CancellationToken,IoRow[]> collect, int remainingMilliseconds) {
            if (remainingMilliseconds<=0 || remainingMilliseconds>3000)
                throw new TimeoutException("Native IO query exceeded 3000ms");
            lock(Sync) {
                if (pending!=null && !pending.IsCompleted)
                    throw new InvalidOperationException("Prior native IO query has not completed");
                var cancel=new CancellationTokenSource();
                pending=Task.Run(() => collect(cancel.Token));
                bool complete;
                try { complete=pending.Wait(remainingMilliseconds); }
                catch (AggregateException error) { cancel.Dispose(); throw error.GetBaseException(); }
                if (!complete) {
                    cancel.Cancel();
                    pending.ContinueWith(task => { if(task.IsFaulted) task.Exception.Handle(error => true); cancel.Dispose(); });
                    throw new TimeoutException("Native IO query exceeded 3000ms");
                }
                cancel.Dispose();
                return pending.Result;
            }
        }
    }
}
