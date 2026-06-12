# frozen_string_literal: true

require "optparse"

module Aiko
  class CLI
    REPL_HELP = <<~HELP
      /exit, /quit  終了 (Ctrl-D も同様)
      /clear        会話履歴をクリア
      /help         このヘルプを表示
    HELP

    def self.start(argv)
      new.start(argv)
    end

    def self.parse(argv)
      options = {}
      parser = OptionParser.new do |opts|
        opts.banner = "Usage: aiko [options] [prompt]"
        opts.on("-w", "--workdir DIR", "Working directory (default: current directory)") { |v| options[:workdir] = v }
        opts.on("-m", "--model MODEL", "Override model name") { |v| options[:model] = v }
        opts.on("--base-url URL", "Override API endpoint") { |v| options[:base_url] = v }
        opts.on("-y", "--yes", "Auto-approve all tool executions") { options[:yes] = true }
        opts.on("--max-iterations N", Integer, "Max agent loop iterations (default: 20)") { |v| options[:max_iterations] = v }
        opts.on("-v", "--version", "Show version") { options[:version] = true }
        opts.on("-h", "--help", "Show help") { options[:help] = true }
      end
      rest = parser.parse(argv)
      options[:help_text] = parser.to_s
      prompt = rest.empty? ? nil : rest.join(" ")
      [options, prompt]
    end

    def start(argv)
      options, prompt = self.class.parse(argv)
      return show_version if options[:version]
      return show_help(options) if options[:help]

      config = Config.load(config_options(options))
      ui = UI.new(auto_approve: options.fetch(:yes, false))
      agent = build_agent(config, ui)
      prompt ? run_oneshot(agent, ui, prompt) : run_repl(agent, ui, config)
    rescue OptionParser::ParseError, ConfigError => e
      warn "Error: #{e.message}"
      2
    end

    private

    def config_options(options)
      options.slice(:workdir, :model, :base_url, :max_iterations)
    end

    def show_version
      puts "aiko #{VERSION}"
      0
    end

    def show_help(options)
      puts options[:help_text]
      0
    end

    def build_agent(config, ui)
      registry = Tools::Registry.new
      [Tools::ReadFile, Tools::WriteFile, Tools::EditFile,
       Tools::ListFiles, Tools::RunCommand, Tools::Search].each do |klass|
        registry.register(klass.new(workdir: config.workdir))
      end
      llm = LLM::OpenAICompatible.new(
        api_key: config.api_key, base_url: config.base_url, model: config.model
      )
      conversation = Conversation.new(system_prompt: SystemPrompt.build(workdir: config.workdir))
      Agent.new(llm: llm, registry: registry, callbacks: ui,
                conversation: conversation, max_iterations: config.max_iterations)
    end

    def run_oneshot(agent, ui, prompt)
      agent.run(prompt)
      0
    rescue LLM::APIError => e
      ui.show_error(e.message)
      1
    rescue Interrupt
      130
    end

    def run_repl(agent, ui, config)
      require "reline"
      ui.puts "aiko #{VERSION} | model: #{config.model} | workdir: #{config.workdir}"
      ui.puts "Type /help for commands, /exit to quit."
      loop do
        line = read_line
        break if line.nil?

        line = line.strip
        next if line.empty?

        if line.start_with?("/")
          break if %w[/exit /quit].include?(line)

          handle_repl_command(agent, ui, line)
        else
          run_repl_turn(agent, ui, line)
        end
      end
      0
    end

    def read_line
      Reline.readline("> ", true)
    rescue Interrupt
      ""
    end

    def handle_repl_command(agent, ui, line)
      case line
      when "/clear"
        agent.conversation.clear
        ui.puts "(会話履歴をクリアしました)"
      when "/help"
        ui.puts REPL_HELP
      else
        ui.show_error("unknown command: #{line} (/help で一覧を表示)")
      end
    end

    def run_repl_turn(agent, ui, line)
      agent.run(line)
    rescue Interrupt
      ui.puts "(中断しました)"
    rescue LLM::APIError => e
      ui.show_error(e.message)
    end
  end
end
