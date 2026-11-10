# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Token whose death creates a bigger token" do
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Reef Beast {3}{U}
      Creature — Worm
      When ~ dies, create a 3/3 blue Fish creature token with "When this token dies, create a 6/6 blue Whale creature token with 'When this token dies, create a 9/9 blue Kraken creature token.'"
      0/1
    TEXT
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedReefBeast)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  def token_named(name) = p1.creatures.find { _1.name == name }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "chains Fish, Whale, Kraken as each token dies" do
    beast = ResolvePermanent("Parsed Reef Beast")
    beast.destroy!
    game.settle!
    fish = token_named("Fish")
    expect(fish).not_to be_nil
    expect([fish.power, fish.toughness]).to eq([3, 3])

    fish.destroy!
    game.settle!
    whale = token_named("Whale")
    expect([whale.power, whale.toughness]).to eq([6, 6])

    whale.destroy!
    game.settle!
    kraken = token_named("Kraken")
    expect([kraken.power, kraken.toughness]).to eq([9, 9])

    kraken.destroy!
    game.settle!
    expect(p1.creatures).to be_empty
  end
end
