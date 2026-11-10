# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Effects::EachOpponentKeepsOnePerType do
  include_context "two player game"

  let(:text) do
    "Parsed Purge {3}{W}{W}\nSorcery\n" \
      "Each opponent chooses an artifact, a creature, an enchantment, and a planeswalker from among the nonland " \
      "permanents they control, then sacrifices the rest.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedPurge)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  def cast!
    spell = Card("Parsed Purge", owner: p1).tap { p1.hand.add(_1) }
    p1.add_mana(white: 5)
    p1.cast(card: spell) { |a| a.pay_mana(generic: { white: 3 }, white: 2) }
    game.stack.resolve!
    game.settle!
  end

  def battlefield_names = p2.permanents.map(&:name)

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "lets the opponent keep one creature and sacrifices the others, leaving lands alone" do
    bears = ResolvePermanent("Grizzly Bears", owner: p2)
    ResolvePermanent("Colossal Dreadmaw", owner: p2)
    ResolvePermanent("Forest", owner: p2)
    cast!

    game.resolve_choice!(target: bears)
    game.settle!

    expect(battlefield_names).to contain_exactly("Grizzly Bears", "Forest")
    expect(game.choices).to be_empty
  end

  it "keeps one per type and skips types the opponent has none of" do
    bears = ResolvePermanent("Grizzly Bears", owner: p2)
    ring = ResolvePermanent("Sol Ring", owner: p2)
    ResolvePermanent("Mind Stone", owner: p2)
    cast!

    game.resolve_choice!(target: ring)
    game.settle!

    expect(battlefield_names).to contain_exactly("Grizzly Bears", "Sol Ring")
  end

  it "does nothing to the caster's permanents" do
    ResolvePermanent("Grizzly Bears", owner: p1)
    ResolvePermanent("Colossal Dreadmaw", owner: p1)
    cast!

    expect(p1.creatures.size).to eq(2)
  end
end
