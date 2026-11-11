# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Parsed 'Target creature gets +3/-3 and loses all creature types until end of turn.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) { "Parsed Inversion {B}\nInstant\nTarget creature gets +3/-3 and loses all creature types until end of turn.\n" }

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  it "pumps the creature and strips its types" do
    creature = ResolvePermanent("Courser Of Kruphix", owner: p2) # 2/4 Elk
    creature2 = ResolvePermanent("Courser Of Kruphix", owner: p1)
    card = Card("Parsed Inversion", owner: p1).tap { p1.hand.add(_1) }
    p1.add_mana(black: 1)
    p1.cast(card:) { |action| action.pay_mana(black: 1).targeting(creature) }
    game.stack.resolve!
    game.settle!

    expect(creature.power).to eq(5)
    expect(creature.toughness).to eq(1)
    expect(creature.lost_creature_types?).to be(true)
    expect(creature2.power).to eq(2)
  end
end
