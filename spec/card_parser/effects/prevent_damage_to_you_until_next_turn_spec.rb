# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Until your next turn, prevent all damage that would be dealt to you." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Ward {1}{W}
      Instant
      Until your next turn, prevent all damage that would be dealt to you.
    TEXT
  end
  let(:card) { Card("Parsed Ward", owner: p1) }

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    p1.hand.add(card)
    go_to_main_phase!
    p1.add_mana(white: 2)
    p1.cast(card:) { |a| a.pay_mana(white: 1, generic: { white: 1 }) }
    game.stack.resolve!
    game.settle!
  end

  it "prevents damage to the caster" do
    expect(p1.prevents_damage?).to be(true)
  end

  it "ends when the caster's next turn begins" do
    game.next_turn
    expect(p1.prevents_damage?).to be(true)
    game.next_turn
    expect(p1.prevents_damage?).to be(false)
  end
end
