# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Create two different tokens" do
  include_context "two player game"

  let(:text) do
    "Parsed Wurm Larva {2}\nArtifact Creature — Phyrexian Wurm\nWhen ~ dies, create a 1/2 black Phyrexian Wurm artifact " \
      "creature token with deathtouch and a 2/1 black Phyrexian Wurm artifact creature token with lifelink.\n1/1\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedWurmLarva)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "creates a deathtouch 1/2 and a lifelink 2/1 when it dies" do
    larva = ResolvePermanent("Parsed Wurm Larva", owner: p1)
    larva.destroy!
    game.settle!
    game.stack.resolve! until game.stack.empty?

    wurms = p1.creatures
    expect(wurms.map { [_1.power, _1.toughness] }).to contain_exactly([1, 2], [2, 1])
    expect(wurms.find { _1.power == 1 }).to have_keyword(:deathtouch)
    expect(wurms.find { _1.power == 2 }).to have_keyword(:lifelink)
  end
end
