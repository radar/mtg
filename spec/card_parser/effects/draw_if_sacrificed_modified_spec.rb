# frozen_string_literal: true

require "spec_helper"

RSpec.describe "As an additional cost to cast ~, sacrifice a creature or sacrifice a modified creature. Destroy target creature or planeswalker. If the modified creature was sacrificed, draw a card." do
  include_context "two player game"

  let(:text) do
    "Parsed Thrower {B}\nSorcery\n" \
      "As an additional cost to cast this spell, sacrifice a creature or sacrifice a modified creature.\n" \
      "Destroy target creature or planeswalker. If the modified creature was sacrificed, draw a card.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedThrower)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:fodder) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let!(:dragon) { ResolvePermanent("Shivan Dragon", owner: p2) }
  let(:card) { Card("Parsed Thrower", owner: p1).tap { p1.hand.add(_1) } }

  def throw_down
    card
    p1.add_mana(black: 1)
    p1.cast(card:) do |action|
      action.pay_mana(black: 1)
      action.pay_sacrifice(fodder)
      action.targeting(dragon)
    end
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "destroys the target and draws nothing when the sacrifice was not modified" do
    card
    hand_size = p1.hand.cards.size
    throw_down
    expect(p2.graveyard.cards.map(&:name)).to include("Shivan Dragon")
    expect(p1.hand.cards.size).to eq(hand_size - 1)
  end

  it "draws a card when the sacrificed creature was modified" do
    fodder.add_counter("+1/+1")
    card
    hand_size = p1.hand.cards.size
    throw_down
    expect(p2.graveyard.cards.map(&:name)).to include("Shivan Dragon")
    expect(p1.hand.cards.size).to eq(hand_size)
  end
end
