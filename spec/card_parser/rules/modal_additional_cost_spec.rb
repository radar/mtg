# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Parsed 'Choose one. If ~'s additional cost was paid, choose both instead.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Strike {1}{W}
      Instant
      As an additional cost to cast ~, you may blight 2.
      Choose one. If ~'s additional cost was paid, choose both instead.
      • You gain 3 life.
      • Draw a card.
    TEXT
  end
  let(:card) { Card("Parsed Strike", owner: p1) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    p1.hand.add(card)
    go_to_main_phase!
  end

  def cast(blight: nil, modes:)
    p1.add_mana(white: 2)
    p1.cast(card:) do |action|
      action.pay_mana(white: 1, generic: { white: 1 })
      action.pay_kicker(blight) if blight
      modes.each { |mode| action.choose_mode(mode) }
    end
    game.stack.resolve!
  end

  it "allows one mode without the additional cost" do
    expect(card.modes_to_choose).to eq(1)
    expect do
      cast(modes: [card.class::Mode1, card.class::Mode2])
    end.to raise_error(Magic::Actions::Cast::InvalidModes, /at most 1/)
  end

  it "allows both modes once the additional cost is paid" do
    life = p1.life
    cast(blight: bears, modes: [card.class::Mode1, card.class::Mode2])

    expect(p1.life).to eq(life + 3)
  end
end
