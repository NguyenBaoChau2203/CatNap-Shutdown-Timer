using System;
using System.IO;
using System.Management.Automation;
using System.Management.Automation.Runspaces;
using System.Reflection;
using System.Text;
using System.Threading;
using System.Windows.Forms;

namespace CatNapHost
{
    internal static class Program
    {
        [STAThread]
        private static int Main(string[] args)
        {
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);

            try
            {
                Assembly entry = Assembly.GetExecutingAssembly();
                string coreScript = ReadEmbeddedText(entry, "CatNapShutdownTimer.Core.psm1");
                string mainScript = ReadEmbeddedText(entry, "CatNapShutdownTimer.ps1");

                InitialSessionState iss = InitialSessionState.CreateDefault();
                using (Runspace runspace = RunspaceFactory.CreateRunspace(iss))
                {
                    runspace.ApartmentState = ApartmentState.STA;
                    runspace.ThreadOptions = PSThreadOptions.UseCurrentThread;
                    runspace.Open();

                    using (PowerShell ps = PowerShell.Create())
                    {
                        ps.Runspace = runspace;

                        ps.AddScript(
                            "param([string]$CoreCode)\r\n" +
                            "$m = New-Module -Name 'CatNapShutdownTimer.Core' -ScriptBlock ([scriptblock]::Create($CoreCode))\r\n" +
                            "Import-Module -ModuleInfo $m -Global -Force | Out-Null"
                        ).AddParameter("CoreCode", coreScript);
                        ps.Invoke();

                        if (ps.HadErrors)
                        {
                            ShowPowerShellErrors("Không thể nạp module xử lý lịch tắt máy.", ps);
                            return 1;
                        }

                        ps.Commands.Clear();
                        ps.Streams.Error.Clear();
                        ps.AddScript(mainScript);
                        ps.Invoke();

                        if (ps.HadErrors)
                        {
                            ShowPowerShellErrors("Không thể khởi chạy giao diện hẹn giờ tắt máy.", ps);
                            return 1;
                        }
                    }
                }

                return 0;
            }
            catch (Exception ex)
            {
                MessageBox.Show(
                    "Không thể khởi động CatNap Shutdown Timer.\r\n\r\nChi tiết: " + ex.Message,
                    "CatNap Shutdown Timer",
                    MessageBoxButtons.OK,
                    MessageBoxIcon.Error
                );
                return 1;
            }
        }

        private static string ReadEmbeddedText(Assembly assembly, string resourceName)
        {
            using (Stream stream = assembly.GetManifestResourceStream(resourceName))
            {
                if (stream == null)
                {
                    throw new FileNotFoundException("Thiếu tài nguyên nhúng: " + resourceName);
                }

                using (StreamReader reader = new StreamReader(stream, Encoding.UTF8, true))
                {
                    return reader.ReadToEnd();
                }
            }
        }

        private static void ShowPowerShellErrors(string header, PowerShell ps)
        {
            StringBuilder sb = new StringBuilder();
            sb.AppendLine(header);
            sb.AppendLine();

            foreach (ErrorRecord err in ps.Streams.Error)
            {
                if (err != null)
                {
                    sb.AppendLine(err.ToString());
                }
            }

            MessageBox.Show(
                sb.ToString().Trim(),
                "CatNap Shutdown Timer",
                MessageBoxButtons.OK,
                MessageBoxIcon.Error
            );
        }
    }
}
