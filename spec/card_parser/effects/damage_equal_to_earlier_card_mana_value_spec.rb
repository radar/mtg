# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Return a card, then damage equal to its mana value" do
  include_context "two player game"

  let(:text) do
    "Parsed Rebirth {2}{R}\nSorcery\nReturn target artifact or creature card from your graveyard to your hand. ~ deals damage equal to that card's mana value to up to one target creature or planeswalker.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedRebirth)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let(:spell) { Card("Parsed Rebirth", owner: p1).tap { p1.hand.add(_1) } }
  let(:bears) { Card("Grizzly Bears", owner: p1).tap { p1.graveyard.add(_1) } }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "returns the card and deals its mana value in damage" do
    victim = ResolvePermanent("Grizzly Bears", owner: p2)
    action = cast_action(card: spell, player: p1)
    action.targeting(bears, victim)
    add_to_stack_and_resolve(action)

    expect(p1.hand.cards).to include(bears)
    expect(p2.graveyard.cards.map(&:name)).to include("Grizzly Bears")
  end

  it "can be cast with only the graveyard target" do
    victim = ResolvePermanent("Grizzly Bears", owner: p2)
    action = cast_action(card: spell, player: p1)
    action.targeting(bears)
    add_to_stack_and_resolve(action)

    expect(p1.hand.cards).to include(bears)
    expect(victim.zone).to be_battlefield
  end
end
