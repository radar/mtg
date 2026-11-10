# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "Parsed 'Tap three untapped creatures you control: ~ gets +3/+0 and gains flying until end of turn.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Kithkeeper {4}{W}\nCreature — Kithkin\nTap three untapped creatures you control: ~ gets +3/+0 and gains flying until end of turn.\n3/3\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  let!(:keeper) { ResolvePermanent("Parsed Kithkeeper", owner: p1) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let!(:other) { ResolvePermanent("Grizzly Bears", owner: p1) }

  def activate!(*creatures)
    p1.activate_ability(ability: keeper.activated_abilities.first) { |a| a.pay_multi_tap(creatures) }
    game.stack.resolve!
    game.tick!
  end

  it "taps three untapped creatures (the source may be one) and pumps" do
    activate!(keeper, bears, other)

    expect([keeper, bears, other]).to all(be_tapped)
    expect(keeper.power).to eq(6)
    expect(keeper).to have_keyword(Magic::Cards::Keywords::FLYING)
  end

  it "can't be paid by tapping only two creatures" do
    expect { activate!(bears, other) }.to raise_error(StandardError)
    expect(keeper.power).to eq(3)
  end
end
