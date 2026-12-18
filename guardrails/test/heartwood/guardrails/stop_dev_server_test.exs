defmodule Heartwood.Guardrails.StopDevServerTest do
  @moduledoc """
  `bin/stop-dev-server` against real listeners: BEAMs started (with
  `elixir -e`) in a throwaway app, one of its worktrees or another
  repository, and `epmd`, Erlang's port mapper, which isn't a BEAM. Each
  listener is on a free port of 127.0.0.1 and killed when its test ends.
  """
  use ExUnit.Case, async: true

  alias Heartwood.Test.GitRepo

  @moduletag :tmp_dir

  @script GitRepo.script("bin/stop-dev-server")

  # Listens on a free port, prints the port and its OS pid, and stops when
  # its standard input closes (when the test's process ends).
  @beam ~S"""
  {:ok, socket} = :gen_tcp.listen(0, ip: {127, 0, 0, 1})
  {:ok, port} = :inet.port(socket)
  IO.puts("#{port} #{System.pid()}")
  IO.read(:eof)
  """

  defp beam!(cwd) do
    handle =
      Port.open({:spawn_executable, System.find_executable("elixir")}, [
        :binary,
        {:line, 256},
        args: ["-e", @beam],
        cd: cwd
      ])

    receive do
      {^handle, {:data, {:eol, line}}} ->
        [port, pid] = String.split(line)
        on_exit(fn -> System.cmd("kill", ["-KILL", pid], stderr_to_stdout: true) end)
        {port, pid}
    after
      30_000 -> flunk("the BEAM listener didn't start")
    end
  end

  defp epmd!(cwd) do
    port = free_port()

    # Through sh only to quiet its complaints about the probes below; exec
    # keeps the pid.
    handle =
      Port.open({:spawn_executable, "/bin/sh"},
        args: ["-c", "exec epmd -port #{port} -address 127.0.0.1 2>/dev/null"],
        cd: cwd
      )

    {:os_pid, pid} = Port.info(handle, :os_pid)
    pid = Integer.to_string(pid)
    on_exit(fn -> System.cmd("kill", ["-KILL", pid], stderr_to_stdout: true) end)
    wait_until(fn -> listening?(port) end)
    {port, pid}
  end

  defp free_port do
    {:ok, socket} = :gen_tcp.listen(0, ip: {127, 0, 0, 1})
    {:ok, port} = :inet.port(socket)
    :gen_tcp.close(socket)
    Integer.to_string(port)
  end

  defp listening?(port) do
    case :gen_tcp.connect(~c"127.0.0.1", String.to_integer(port), [], 1_000) do
      {:ok, socket} -> :gen_tcp.close(socket) == :ok
      {:error, _} -> false
    end
  end

  defp alive?(pid), do: match?({_, 0}, System.cmd("kill", ["-0", pid], stderr_to_stdout: true))

  defp wait_until(fun, tries \\ 100) do
    cond do
      fun.() ->
        :ok

      tries == 0 ->
        flunk("timed out")

      true ->
        Process.sleep(100)
        wait_until(fun, tries - 1)
    end
  end

  defp app!(dir), do: GitRepo.init!(Path.join(dir, "app"))

  defp stop(dir, args), do: GitRepo.cmd(dir, @script, args)

  test "stops a BEAM started from the repository", %{tmp_dir: tmp} do
    app = app!(tmp)
    {port, pid} = beam!(app)

    assert {out, 0} = stop(app, [port])
    assert out =~ "stop-dev-server: stopped the BEAM (pid #{pid}) on port #{port}"
    refute alive?(pid)
    refute listening?(port)
  end

  test "stops one started from another worktree of the repository", %{tmp_dir: tmp} do
    app = app!(tmp)
    worktree = Path.join(tmp, "worktree")
    GitRepo.git!(app, ["worktree", "add", "-q", "-b", "feature", worktree])
    {port, pid} = beam!(worktree)

    assert {_, 0} = stop(app, [port])
    refute alive?(pid)
  end

  test "refuses a protected port, even for the repository's BEAM", %{tmp_dir: tmp} do
    app = app!(tmp)
    {port, pid} = beam!(app)
    GitRepo.settings!(app, ~s|HEARTWOOD_PROTECTED_PORTS="4444 #{port}"\n|)

    assert {out, 1} = stop(app, [port])
    assert out =~ "port #{port} is the maintainer's (HEARTWOOD_PROTECTED_PORTS); refusing"
    assert alive?(pid)
  end

  test "refuses a process that isn't a BEAM", %{tmp_dir: tmp} do
    app = app!(tmp)
    {port, pid} = epmd!(app)

    assert {out, 1} = stop(app, [port])
    assert out =~ "port #{port} belongs to 'epmd' (pid #{pid}), not a BEAM process; leaving it"
    assert alive?(pid)
  end

  test "refuses a BEAM started from another repository", %{tmp_dir: tmp} do
    app = app!(tmp)
    other = Path.join(tmp, "other")
    File.mkdir_p!(other)
    GitRepo.git!(other, ["init", "-q"])
    {port, pid} = beam!(other)

    assert {out, 1} = stop(app, [port])
    assert out =~ "the BEAM on port #{port} (pid #{pid}) was started from"
    assert out =~ "not this repository; leaving it"
    assert alive?(pid)
  end

  test "a port nothing listens on is already stopped", %{tmp_dir: tmp} do
    app = app!(tmp)
    port = free_port()

    assert {out, 0} = stop(app, [port])
    assert out =~ "stop-dev-server: nothing is listening on port #{port}"
  end

  test "refuses without the settings, or with a protected port it can't read",
       %{tmp_dir: tmp} do
    app = app!(tmp)
    {port, pid} = beam!(app)

    GitRepo.settings!(app, ~s|HEARTWOOD_PROTECTED_PORTS="44x"\n|)
    assert {out, 1} = stop(app, [port])
    assert out =~ "HEARTWOOD_PROTECTED_PORTS holds '44x', which isn't a port"

    File.rm!(Path.join(app, "dev/guardrails/config.sh"))
    assert {out, 1} = stop(app, [port])
    assert out =~ "dev/guardrails/config.sh is missing, so the protected ports are unknown"

    assert alive?(pid)
  end

  test "refuses anything but one port", %{tmp_dir: tmp} do
    app = app!(tmp)

    for args <- [[], ["abc"], ["0"], ["65536"], ["4000", "4001"]] do
      assert {out, 2} = stop(app, args)
      assert out =~ "usage:"
    end
  end
end
