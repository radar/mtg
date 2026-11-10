# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Target player scries X, then draws a card." do
  include_context "two player game"

  let(:text) do
    "Parsed Xscry {X}{C}{C}\nKindred Instant — Eldrazi\nChoose two —\n" \
      "• Target player scries X, then draws a card.\n" \
      "• Exile target creature.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedXscry)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  let(:card) { Card("Parsed Xscry", owner: p1) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p2) }

  def cast(x: 2)
    p1.hand.add(card)
    p1.add_mana(colorless: x + 2)
    p1.cast(card:, value_for_x: x) do |action|
      action.choose_mode(Magic::Cards::ParsedXscry::Mode1) { _1.targeting(p2) }
      action.choose_mode(Magic::Cards::ParsedXscry::Mode2) { _1.targeting(bears) }
      action.pay_mana(x: { colorless: x }, colorless: 2)
    end
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "has the target player scry X, then draw" do
    top = p2.library.cards.first(2)
    hand_size = p2.hand.count
    cast(x: 2)

    choice = game.choices.first
    expect(choice.chooser).to eq(p2)
    expect(choice.amount).to eq(2)
    game.resolve_choice!(top: [top[1]], bottom: [top[0]])

    expect(p2.hand.count).to eq(hand_size + 1)
    expect(p2.hand.cards).to include(top[1])
    expect(p2.library.cards.last).to eq(top[0])
  end
end
