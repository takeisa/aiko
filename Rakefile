# frozen_string_literal: true

require "bundler/gem_tasks"   # build / install / release
require "rake/testtask"

Rake::TestTask.new(:test) do |t|
  t.libs << "test" << "lib"
  t.test_files = FileList["test/**/test_*.rb"]
end

desc "Run aiko in development (rake run -- [args...])"
task :run do
  args = ARGV.drop_while { |a| a != "--" }.drop(1)
  exec RbConfig.ruby, "-Ilib", "exe/aiko", *args
end

task default: :test
