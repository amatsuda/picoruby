# Launches the generated test file as Picotest's runner does, again and again
limit = Time.now + ARGV[0].to_i
runs = 0
bad = 0
kinds = Hash.new(0)
cmd = "#{Dir.pwd}/build/picoruby-test/bin/picoruby /tmp/SocketIOTest.rb"
while Time.now < limit
  runs += 1
  out = nil
  File.open("/tmp/SocketIOTest_error", "w") do |error|
    IO.popen(cmd, err: error.fileno) do |io|
      dog = Thread.new { sleep 90; Process.kill(:ABRT, io.pid) }
      out = io.read.to_s.scrub
      dog.kill
    end
  end
  st = $?
  next if st.success? && out.include?("----\n")
  bad += 1
  why = File.read("/tmp/SocketIOTest_error")[/NoMemoryError|Out of memory/]
  kinds["#{st.termsig ? "SIG#{st.termsig}" : "exit#{st.exitstatus}"} #{why}"] += 1
  puts "BAD run #{runs}: #{st} #{why}", out[-500..] || out, File.read("/tmp/SocketIOTest_error")[-300..]
  $stdout.flush
  core = Dir["/tmp/core.*"].max_by { |f| File.mtime(f) }
  if core && bad <= 6
    system("sudo", "gdb", "-batch", "-ex", "info threads", "-ex", "bt full 12", "-ex", "thread apply all bt 60", "-ex", "info registers",
           "-ex", "x/10i $pc-20", "build/picoruby-test/bin/picoruby", core, err: "/dev/null")
  end
  system("sudo rm -f /tmp/core.*")
end
puts "RESULT #{ENV['CODE']}: #{runs} runs, #{bad} bad #{kinds}"
