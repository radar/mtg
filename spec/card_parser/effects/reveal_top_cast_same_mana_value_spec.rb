# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Whenever an opponent casts a spell, you may reveal the top card of your library. If you do, you may cast that card without paying its mana cost if the two spells have the same mana value." do
  include_context "two player game"

  let(:text) do
    "Parsed Balance {R}{R}\nEnchantment\n" \
      "Whenever an opponent casts a spell, you may reveal the top card of your library. If you do, you may cast that card without paying its mana cost if the two spells have the same mana value.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedBalance)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
    ResolvePermanent("Parsed Balance")
  end

  let(:top) { Card("Lightning Bolt", owner: p1) }

  def opponent_casts(name)
    spell = Card(name, owner: p2)
    p2.hand.add(spell)
    p2.add_mana(red: 1)
    p2.cast(card: spell) { |a| a.pay_mana(red: 1).targeting(p1) }
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "casts a same-mana-value top card for free" do
    p1.library.add(top)
    opponent_casts("Shock")
    game.resolve_choice! # reveal
    game.resolve_choice! # cast
    game.resolve_choice!(target: p2) # Bolt's target

    expect(game.stack.cards.map(&:name)).to include("Lightning Bolt")
  end

  it "does nothing when the mana values differ" do
    p1.library.add(Card("Grizzly Bears", owner: p1))
    opponent_casts("Shock")
    game.resolve_choice!

    expect(game.choices).to be_empty
    expect(game.stack.cards.map(&:name)).not_to include("Grizzly Bears")
  end
end
