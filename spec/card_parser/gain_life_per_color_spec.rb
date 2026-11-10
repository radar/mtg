# frozen_string_literal: true

require "spec_helper"

RSpec.describe "gain 1 life for each of its colors" do
  include_context "two player game"

  before do
    unless Magic::Cards.const_defined?(:ParsedHueBreath)
      text = "Parsed Hue Breath {3}{B}{B}\nInstant\n" \
             "Destroy target creature or planeswalker. You gain 1 life for each of its colors.\n"
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  def breathe_at(target)
    card = Card("Parsed Hue Breath", owner: p1)
    p1.hand.add(card)
    p1.add_mana(black: 5)
    p1.cast(card:) do |action|
      action.pay_mana(black: 2, generic: { black: 3 })
      action.targeting(target)
    end
    game.stack.resolve!
    game.settle!
  end

  it "gains one life for a monocoloured creature" do
    bears = ResolvePermanent("Grizzly Bears", owner: p2)
    breathe_at(bears)

    expect(p2.graveyard.cards.map(&:name)).to eq(["Grizzly Bears"])
    expect(p1.life).to eq(21)
  end

  it "gains two life for a two-coloured creature" do
    gold = ResolvePermanent("Soulherder", owner: p2)
    breathe_at(gold)

    expect(p1.life).to eq(22)
  end
end
