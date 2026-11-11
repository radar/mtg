# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "\"~ gets +1/+0 as long as any player controls a black permanent.\" (Knight of Grace)" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) { "Parsed Grace Knight {1}{W}\nCreature — Human Knight\nFirst strike\n~ gets +1/+0 as long as any player controls a black permanent.\n2/2\n" }

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  let!(:knight) { ResolvePermanent("Parsed Grace Knight", owner: p1) }

  it "is 2/2 with no black permanent around" do
    ResolvePermanent("Grizzly Bears", owner: p1)
    game.tick!
    expect([knight.power, knight.toughness]).to eq([2, 2])
  end

  it "gets +1/+0 while an opponent controls a black permanent" do
    ResolvePermanent("Walking Corpse", owner: p2)
    game.tick!
    expect([knight.power, knight.toughness]).to eq([3, 2])
  end

  it "gets +1/+0 while you control a black permanent" do
    ResolvePermanent("Walking Corpse", owner: p1)
    game.tick!
    expect(knight.power).to eq(3)
  end
end
