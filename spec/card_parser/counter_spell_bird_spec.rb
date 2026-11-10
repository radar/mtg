# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Counter target artifact, creature, or planeswalker spell. Its controller creates a 2/2 Bird" do
  include_context "two player game"

  before do
    unless Magic::Cards.const_defined?(:ParsedSerenade)
      text = "Parsed Serenade {3}{U}\nInstant\n" \
             "Counter target artifact, creature, or planeswalker spell. Its controller creates a 2/2 blue Bird creature token with flying.\n"
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  def serenade_at(spell)
    card = Card("Parsed Serenade", owner: p1)
    p1.hand.add(card)
    p1.add_mana(blue: 4)
    p1.cast(card:) { |a| a.pay_mana(blue: 1, generic: { blue: 3 }).targeting(spell) }
    game.stack.resolve!
    game.settle!
  end

  it "counters a creature spell and gives its controller a Bird" do
    go_to_main_phase_for!(p2)
    p2.add_mana(green: 2)
    p2.cast(card: Card("Grizzly Bears", owner: p2)) { |a| a.pay_mana(green: 1, generic: { green: 1 }) }
    serenade_at(game.stack.spells.first)

    expect(p2.graveyard.cards.map(&:name)).to eq(["Grizzly Bears"])
    expect(p2.creatures.map(&:name)).to eq(["Bird"])
    expect(p1.creatures).to be_empty
  end

  it "cannot target an instant spell" do
    p2.add_mana(red: 1)
    p2.cast(card: Card("Shock", owner: p2)) { |a| a.pay_mana(red: 1).targeting(p1) }

    expect(Card("Parsed Serenade", owner: p1).target_choices).to be_empty
  end
end
