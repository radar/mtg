# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "Parsed 'If a creature entered the battlefield under your control this turn, draw a card.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) { "Parsed Charge {1}{G}\nInstant\nTarget creature gets +3/+3 until end of turn. If a creature entered the battlefield under your control this turn, draw a card.\n" }

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  def cast_charge(target)
    card = Card("Parsed Charge", owner: p1)
    p1.hand.add(card)
    p1.add_mana(green: 2)
    p1.cast(card:) { |a| a.pay_mana(generic: { green: 1 }, green: 1).targeting(target) }
    game.stack.resolve!
  end

  it "draws when a creature entered under your control this turn" do
    target = ResolvePermanent("Grizzly Bears", owner: p1)
    game.settle!
    expect { cast_charge(target) }.to change { p1.hand.count }.by(1)
    expect(target.power).to eq(5)
  end

  it "does not draw when none entered this turn" do
    target = ResolvePermanent("Grizzly Bears", owner: p1)
    game.current_turn.events.reject! { _1.is_a?(Magic::Events::EnteredTheBattlefield) }
    expect { cast_charge(target) }.to change { p1.hand.count }.by(0)
  end
end
