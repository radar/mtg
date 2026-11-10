# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"If a triggered ability of a colorless spell you control or another colorless permanent you control triggers, that ability triggers an additional time.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Echo Doubler {2}\nEnchantment\n" \
      "If a triggered ability of a colorless spell you control or another colorless permanent you control triggers, that ability triggers an additional time.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedEchoDoubler)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:doubler) { ResolvePermanent("Parsed Echo Doubler", owner: p1) }

  def search_prompts = game.choices.select { _1.is_a?(Magic::Cards::SolemnSimulacrum::MaySearchChoice) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "makes a colorless permanent's trigger happen an additional time" do
    ResolvePermanent("Solemn Simulacrum", owner: p1)

    expect(search_prompts.size).to eq(1)
    game.skip_choice!
    game.settle!
    game.stack.resolve!
    expect(search_prompts.size).to eq(1)
    game.skip_choice!
    game.settle!
    game.stack.resolve!
    expect(search_prompts).to be_empty
  end

  it "does not double an opponent's colorless permanent" do
    ResolvePermanent("Solemn Simulacrum", owner: p2)
    game.skip_choice!
    game.settle!
    game.stack.resolve!

    expect(search_prompts).to be_empty
  end

  it "does not double its own triggers" do
    expect(doubler.static_abilities.first.doubles_trigger_for?(doubler, nil)).to be(false)
  end
end
