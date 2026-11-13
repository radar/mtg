# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe Magic::CardParser::Rules::FlashForExtraCost do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Tide Harbinger {U}{U}\nCreature — Merfolk Wizard\n" \
      "You may cast this spell as though it had flash if you pay {2} more to cast it.\n" \
      "When ~ enters, you may return target tapped creature an opponent controls to its owner's hand.\n2/2\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
  end

  let(:harbinger) { Card("Parsed Tide Harbinger", owner: p1).tap { p1.hand.add(_1) } }

  # Turn 1 is still in its beginning step, so casting it now needs flash.
  it "can be cast at instant speed by paying {2} more" do
    p1.add_mana(blue: 4)
    p1.cast(card: harbinger) { _1.pay_for_flash.pay_mana(generic: { blue: 2 }, blue: 2) }
    game.stack.resolve!

    expect(p1.creatures.map(&:name)).to include("Parsed Tide Harbinger")
    expect(p1.mana_pool.values.sum).to eq(0)
  end

  it "can't be cast at instant speed without the extra payment" do
    p1.add_mana(blue: 2)

    expect { p1.cast(card: harbinger) { _1.pay_mana(blue: 2) } }.to raise_error(Magic::IllegalAction)
  end

  it "costs its normal mana cost at sorcery speed" do
    go_to_main_phase!
    p1.add_mana(blue: 2)
    p1.cast(card: harbinger) { _1.pay_mana(blue: 2) }
    game.stack.resolve!

    expect(p1.creatures.map(&:name)).to include("Parsed Tide Harbinger")
  end
end
