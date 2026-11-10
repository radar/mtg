# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Whenever a player casts a spell, if no mana was spent to cast it, counter that spell" do
  include_context "two player game"

  let(:text) do
    "Parsed Free Warden {1}\nArtifact\nWhenever a player casts a spell, if no mana was spent to cast it, counter that spell.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedFreeWarden)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    ResolvePermanent("Parsed Free Warden", owner: p1)
    go_to_main_phase!
  end

  def resolve_stack
    game.settle!
    game.stack.resolve! until game.stack.empty?
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "counters a spell cast for no mana" do
    crypt = Card("Tormod's Crypt", owner: p1)
    p1.hand.add(crypt)
    p1.cast(card: crypt)
    resolve_stack

    expect(p1.graveyard.cards).to include(crypt)
    expect(p1.permanents.map(&:card)).not_to include(crypt)
  end

  it "does not counter a spell that mana was spent on" do
    greaves = Card("Lightning Greaves", owner: p1)
    p1.hand.add(greaves)
    p1.add_mana(red: 2)
    p1.cast(card: greaves) { |a| a.pay_mana(generic: { red: 2 }) }
    resolve_stack

    expect(p1.permanents.map(&:card)).to include(greaves)
  end
end
