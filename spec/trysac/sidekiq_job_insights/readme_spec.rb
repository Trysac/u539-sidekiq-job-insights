# frozen_string_literal: true

require "open3"
require "rbconfig"

RSpec.describe "README examples" do
  let(:root) { File.expand_path("../../..", __dir__) }
  let(:examples) do
    blocks = File.read(File.join(root, "README.md"), encoding: "UTF-8").scan(/```ruby\n(.*?)```/m).flatten
    blocks.reject { |code| code.start_with?("# Gemfile") }
  end

  def run_example(code)
    out, err, status = Open3.capture3(RbConfig.ruby, "-I", File.join(root, "lib"), "-e", code)
    raise err unless status.success?

    out.lines(chomp: true)
  end

  it "has the middleware and the report examples" do
    expect(examples.grep(/server_middleware|insights\.report/).size).to eq(2)
  end

  it "runs every example, and each prints what it says" do
    promised = examples.map { |code| code.scan(/# => (.*)$/).flatten }
    expect(examples.map { |code| run_example(code) }).to eq(promised)
  end
end
