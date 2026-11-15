# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "CardParser generated buyback, in play" do
  include CardParserHelpers
  include_context "two player game"

  WHISPERS_OF_THE_MUSE = "Whispers of the Muse {U}\nInstant\nBuyback {5}\nDraw a card.\n"

  it "generates the buyback cost as the card's kicker cost" do
    expect(generate(WHISPERS_OF_THE_MUSE)).to include("kicker_cost generic: 5\n", "buyback\n")
  end

  it "leaves non-mana buyback costs unparsed" do
    report = Magic::CardParser::Coverage.check("Forbid {1}{U}{U}\nInstant\nBuyback—Discard two cards.\nCounter target spell.\n")
    expect(report.unsupported.map(&:text)).to eq(["Buyback—Discard two cards."])
  end

  context "Whispers of the Muse" do
    before { load_card(WHISPERS_OF_THE_MUSE) }

    let!(:whispers) { Card("Whispers Of The Muse", owner: p1).tap { p1.hand.add(_1) } }

    def cast!(buyback:)
      p1.add_mana(blue: buyback ? 6 : 1)
      p1.cast(card: whispers) do |action|
        action.pay_mana(blue: 1)
        action.pay_kicker(generic: { blue: 5 }) if buyback
      end
    end

    it "returns to its owner's hand when the buyback cost was paid, and goes to the graveyard when it wasn't" do
      hand_size = p1.hand.cards.size
      cast!(buyback: true)
      game.stack.resolve!
      expect(whispers.zone).to be_hand
      expect(p1.hand.cards.size).to eq(hand_size + 1)

      cast!(buyback: false)
      game.stack.resolve!
      expect(whispers.zone).to be_graveyard
      expect(p1.hand.cards.size).to eq(hand_size + 1)
    end

    it "goes to the graveyard when countered, even with buyback paid" do
      cast!(buyback: true)
      p2.add_mana(blue: 3)
      spell = game.stack.first
      p2.cast(card: Card("Cancel", owner: p2)) { _1.pay_mana(generic: { blue: 1 }, blue: 2).targeting(spell) }
      game.stack.resolve!
      game.settle!

      expect(whispers.zone).to be_graveyard
    end
  end
end
