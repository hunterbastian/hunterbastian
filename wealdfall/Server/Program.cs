// Dedicated Wealdfall server:  dotnet run --project Server -- [port]
using System;
using System.Net.Sockets;
using System.Runtime.InteropServices;
using System.Threading;
using Wealdfall;

int port = 7777;
if (args.Length > 0 && (!int.TryParse(args[0], out port) || port < 1 || port > 65535))
{
    Console.Error.WriteLine("Usage: WealdfallServer [port 1-65535]");
    return 2;
}

var relay = new Relay(port);
try { relay.Start(); }
catch (SocketException e)
{
    Console.Error.WriteLine($"Could not open port {port}: {e.Message}");
    return 1;
}
Console.WriteLine($"The march gathers on port {port}. Ctrl+C to end it.");

using var quit = new ManualResetEventSlim();
void Quit(PosixSignalContext c) { c.Cancel = true; quit.Set(); }
using var onInt = PosixSignalRegistration.Create(PosixSignal.SIGINT, Quit);
using var onTerm = PosixSignalRegistration.Create(PosixSignal.SIGTERM, Quit);

int shown = 0;
while (!quit.Wait(1000))
    if (relay.Count != shown) Console.WriteLine($"{DateTime.Now:HH:mm:ss}  wardens: {shown = relay.Count}");

relay.Stop();
Console.WriteLine("The march is over.");
return 0;
