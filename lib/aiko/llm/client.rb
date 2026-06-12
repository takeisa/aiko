# frozen_string_literal: true

module Aiko
  module LLM
    class Client
      # messages: OpenAI互換形式のメッセージ配列
      # tools:    OpenAI互換形式のツール定義配列（空配列可）
      # 戻り値:   Aiko::LLM::Response
      def chat(messages:, tools: [])
        raise NotImplementedError
      end
    end
  end
end
