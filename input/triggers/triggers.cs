// Sets the adaptive triggers of PS5 controllers (DualSense and DualSense Edge), which Godot cannot reach itself.
// Reads lines from the game: <serial, hex only> <R or L> <11 effect bytes as hex>. Lets every trigger go when the game closes.
// It only marks the trigger bytes as changed, so rumble and lights stay with whoever set them.
// Build (build.ps1): csc /target:winexe /out:triggers.exe triggers.cs
//   triggers.exe --list    prints each controller and which effect its triggers report: 0 none
using System;
using System.Collections.Generic;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using Microsoft.Win32.SafeHandles;

static class Triggers {
	[StructLayout(LayoutKind.Sequential)] struct IfaceData { public int size; public Guid guid; public int flags; public IntPtr reserved; }
	[StructLayout(LayoutKind.Sequential)] struct Attributes { public int size; public ushort vendor, product, version; }
	[StructLayout(LayoutKind.Sequential)] struct Caps {
		public ushort usage, page, input, output, feature;
		[MarshalAs(UnmanagedType.ByValArray, SizeConst = 27)] public ushort[] rest;
	}
	[DllImport("hid.dll")] static extern void HidD_GetHidGuid(out Guid g);
	[DllImport("hid.dll")] static extern bool HidD_GetAttributes(SafeFileHandle h, ref Attributes a);
	[DllImport("hid.dll")] static extern bool HidD_GetFeature(SafeFileHandle h, byte[] data, int size);
	[DllImport("hid.dll")] static extern bool HidD_GetSerialNumberString(SafeFileHandle h, byte[] data, int size);
	[DllImport("hid.dll")] static extern bool HidD_GetPreparsedData(SafeFileHandle h, out IntPtr data);
	[DllImport("hid.dll")] static extern bool HidD_FreePreparsedData(IntPtr data);
	[DllImport("hid.dll")] static extern int HidP_GetCaps(IntPtr data, out Caps caps);
	[DllImport("setupapi.dll", CharSet = CharSet.Unicode)] static extern IntPtr SetupDiGetClassDevsW(ref Guid g, IntPtr e, IntPtr w, int flags);
	[DllImport("setupapi.dll")] static extern bool SetupDiEnumDeviceInterfaces(IntPtr set, IntPtr info, ref Guid g, int i, ref IfaceData data);
	[DllImport("setupapi.dll", CharSet = CharSet.Unicode)] static extern bool SetupDiGetDeviceInterfaceDetailW(IntPtr set, ref IfaceData data, IntPtr detail, int size, out int needed, IntPtr info);
	[DllImport("setupapi.dll")] static extern bool SetupDiDestroyDeviceInfoList(IntPtr set);
	[DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)] static extern SafeFileHandle CreateFileW(string path, uint access, uint share, IntPtr sec, uint how, uint flags, IntPtr t);
	[DllImport("kernel32.dll", SetLastError = true)] static extern bool WriteFile(SafeFileHandle h, byte[] data, int size, out int done, IntPtr o);
	[DllImport("kernel32.dll", SetLastError = true)] static extern bool ReadFile(SafeFileHandle h, byte[] data, int size, out int done, IntPtr o);

	class Pad { public SafeFileHandle handle; public string serial; public int output, input; public bool wireless; public byte turn; public byte[] right = Off(), left = Off(); }

	static byte[] Off() { var b = new byte[11]; b[0] = 0x05; return b; }

	static List<string> Paths() {
		var found = new List<string>();
		Guid g; HidD_GetHidGuid(out g);
		IntPtr set = SetupDiGetClassDevsW(ref g, IntPtr.Zero, IntPtr.Zero, 0x12);
		var d = new IfaceData(); d.size = Marshal.SizeOf(typeof(IfaceData));
		for (int i = 0; SetupDiEnumDeviceInterfaces(set, IntPtr.Zero, ref g, i, ref d); i++) {
			int need;
			SetupDiGetDeviceInterfaceDetailW(set, ref d, IntPtr.Zero, 0, out need, IntPtr.Zero);
			if (need <= 0) continue;
			IntPtr mem = Marshal.AllocHGlobal(need);
			Marshal.WriteInt32(mem, IntPtr.Size == 8 ? 8 : 6);
			if (SetupDiGetDeviceInterfaceDetailW(set, ref d, mem, need, out need, IntPtr.Zero)) found.Add(Marshal.PtrToStringUni(new IntPtr(mem.ToInt64() + 4)));
			Marshal.FreeHGlobal(mem);
		}
		SetupDiDestroyDeviceInfoList(set);
		return found;
	}

	static string Plain(string s) {
		var b = new StringBuilder();
		foreach (char c in s.ToLowerInvariant()) if (Uri.IsHexDigit(c)) b.Append(c);
		return b.ToString();
	}

	static Dictionary<string, Pad> Find() {
		var pads = new Dictionary<string, Pad>();
		foreach (string path in Paths()) {
			// Look without touching first: only Sony's controllers are ever opened for writing.
			var a = new Attributes(); a.size = Marshal.SizeOf(typeof(Attributes));
			using (var peek = CreateFileW(path, 0, 3, IntPtr.Zero, 3, 0, IntPtr.Zero)) {
				if (peek.IsInvalid || !HidD_GetAttributes(peek, ref a)) continue;
			}
			if (a.vendor != 0x054C || (a.product != 0x0CE6 && a.product != 0x0DF2)) continue;
			var h = CreateFileW(path, 0xC0000000, 3, IntPtr.Zero, 3, 0, IntPtr.Zero);
			if (h.IsInvalid) continue;
			IntPtr pre; Caps caps;
			if (!HidD_GetPreparsedData(h, out pre)) { h.Dispose(); continue; }
			HidP_GetCaps(pre, out caps);
			HidD_FreePreparsedData(pre);
			var p = new Pad(); p.handle = h; p.output = caps.output; p.input = caps.input; p.wireless = caps.output > 100;
			var mac = new byte[Math.Max(20, (int)caps.feature)]; mac[0] = 9;
			if (HidD_GetFeature(h, mac, mac.Length)) for (int i = 6; i > 0; i--) p.serial += mac[i].ToString("x2");
			else {
				var s = new byte[256];
				if (HidD_GetSerialNumberString(h, s, s.Length)) p.serial = Plain(Encoding.Unicode.GetString(s).Split('\0')[0]);
			}
			if (string.IsNullOrEmpty(p.serial) || pads.ContainsKey(p.serial)) h.Dispose();
			else pads[p.serial] = p;
		}
		return pads;
	}

	static uint Crc(byte[] data, int n) {
		uint c = 0xFFFFFFFF;
		for (int i = -1; i < n; i++) {
			c ^= i < 0 ? (byte)0xA2 : data[i];
			for (int k = 0; k < 8; k++) c = (c & 1) != 0 ? (c >> 1) ^ 0xEDB88320 : c >> 1;
		}
		return ~c;
	}

	static bool Send(Pad p) {
		var r = new byte[p.wireless ? Math.Max(78, p.output) : Math.Max(48, p.output)];
		int at = 1;
		if (p.wireless) { r[0] = 0x31; r[1] = (byte)(p.turn << 4); p.turn = (byte)((p.turn + 1) & 15); r[2] = 0x10; at = 3; }
		else r[0] = 0x02;
		r[at] = 0x0C;                       // both triggers, nothing else
		Array.Copy(p.right, 0, r, at + 10, 11);
		Array.Copy(p.left, 0, r, at + 21, 11);
		if (p.wireless) BitConverter.GetBytes(Crc(r, 74)).CopyTo(r, 74);
		int done;
		return WriteFile(p.handle, r, r.Length, out done, IntPtr.Zero);
	}

	static void List() {
		foreach (var p in Find().Values) {
			var r = new byte[p.input]; int done;
			ReadFile(p.handle, r, r.Length, out done, IntPtr.Zero);
			int at = r[0] == 0x31 ? 2 : 1;
			Console.WriteLine("{0} {1} right effect {2} left effect {3}", p.serial, p.wireless ? "bluetooth" : "usb", r[at + 47] & 15, r[at + 47] >> 4);
		}
	}

	static void Main(string[] args) {
		if (args.Length > 0 && args[0] == "--list") { List(); return; }
		var pads = Find();
		var looked = DateTime.UtcNow;
		string line;
		while ((line = Console.In.ReadLine()) != null) {
			var w = line.Trim().Split(' ');
			if (w.Length != 3 || w[2].Length != 22) continue;
			var effect = new byte[11];
			try { for (int i = 0; i < 11; i++) effect[i] = Convert.ToByte(w[2].Substring(i * 2, 2), 16); }
			catch (FormatException) { continue; }
			string id = Plain(w[0]);
			for (int go = 0; go < 2; go++) {
				Pad p;
				if (pads.TryGetValue(id, out p)) {
					if (w[1] == "L") p.left = effect; else p.right = effect;
					if (Send(p)) break;
				}
				// Unplugged, or plugged in since: look again, though not on every shot.
				if (go > 0 || (DateTime.UtcNow - looked).TotalSeconds < 2) break;
				foreach (var o in pads.Values) o.handle.Dispose();
				pads = Find();
				looked = DateTime.UtcNow;
			}
		}
		foreach (var p in pads.Values) { p.right = Off(); p.left = Off(); Send(p); }
	}
}
