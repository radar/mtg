# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Whenever you cast or copy an instant or sorcery spell, discard a card, then draw a card. If this is the second time this ability has resolved this turn, ~ deals 2 damage to each opponent and each creature they control. If it's the third time, add {R}{R}{R}{R}." do
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Dancer {2}{R}{R}
      Legendary Creature — Elemental Shaman
      Whenever you cast or copy an instant or sorcery spell, discard a card, then draw a card. If this is the second time this ability has resolved this turn, ~ deals 2 damage to each opponent and each creature they control. If it's the third time, add {R}{R}{R}{R}.
      4/4
    TEXT
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedDancer)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:dancer) { ResolvePermanent("Parsed Dancer", owner: p1) }

  def magecraft!
    p1.add_mana(red: 1)
    p1.cast(card: Card("Shock", owner: p1)) { |a| a.pay_mana(red: 1); a.targeting(p2) }
    game.settle!
    game.stack.resolve!
    game.resolve_choice!(card: p1.hand.cards.first) if game.choices.any?
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "discards a card then draws a card when an instant is cast" do
    hand_before = p1.hand.cards.size
    magecraft!

    expect(p1.hand.cards.size).to eq(hand_before)
    expect(p1.graveyard.cards.size).to eq(2)
  end

  it "deals 2 damage to each opponent and their creatures the second time" do
    ResolvePermanent("Grizzly Bears", owner: p2)
    2.times { magecraft! }

    expect(p2.graveyard.cards.map(&:name)).to include("Grizzly Bears")
    expect(p2.life).to eq(20 - 2 - 2 - 2)
  end

  it "adds {R}{R}{R}{R} the third time" do
    3.times { magecraft! }

    expect(p1.mana_pool[:red]).to eq(4)
  end

  it "triggers when an instant spell is copied" do
    Magic::CopyEffect.resolve_with_choice!(actor: Card("Shock", owner: p1), receiver: Card("Shock", owner: p1), targets: [p2])
    game.settle!
    game.skip_choice!
    game.settle!
    game.stack.resolve!

    expect(game.choices.any? { _1.class.name.end_with?("DiscardThenDraw") }).to be(true)
  end

  it "does not trigger on a creature spell" do
    p1.add_mana(green: 2)
    p1.cast(card: Card("Grizzly Bears", owner: p1)) { |a| a.pay_mana(generic: { green: 1 }, green: 1) }
    game.settle!

    expect(game.choices).to be_empty
  end
end
