# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Put a +1/+1 counter on each creature you control. Those creatures gain vigilance until end of turn." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Felidar {3}{W}\nEnchantment\nLandfall — Whenever a land you control enters, choose one —\n" \
      "• Create a 2/2 white Cat Beast creature token.\n" \
      "• Put a +1/+1 counter on each creature you control. Those creatures gain vigilance until end of turn.\n"
  end

  before do
    load_card(text)
    ResolvePermanent("Parsed Felidar", owner: p1)
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "puts a counter on each of your creatures and gives them vigilance until end of turn" do
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    theirs = ResolvePermanent("Grizzly Bears", owner: p2)
    ResolvePermanent("Forest", owner: p1)
    game.resolve_choice!(mode: 1)

    vigilance = Magic::Cards::Keywords::VIGILANCE
    expect(bears.power).to eq(3)
    expect(bears.keywords).to include(vigilance)
    expect(theirs.power).to eq(2)
    expect(theirs.keywords).not_to include(vigilance)

    current_turn.end!
    current_turn.cleanup!
    expect(bears.keywords).not_to include(vigilance)
    expect(bears.power).to eq(3)
  end

  it "creates a Cat Beast with the first mode" do
    ResolvePermanent("Forest", owner: p1)
    game.resolve_choice!(mode: 0)
    expect(p1.creatures.map(&:name)).to eq(["Cat Beast"])
  end
end

RSpec.describe "Those creatures / they gain ...: \"each other creature you control\" and \"each <Type> you control\"" do
  include CardParserHelpers
  include_context "two player game"

  let(:trample) { Magic::Cards::Keywords::TRAMPLE }

  it "gives only the other creatures the keyword (Spider-Man, Miles Morales)" do
    text = "Parsed Miles {2}{G}\nCreature — Spider Human Hero\n" \
           "Whenever ~ enters or attacks, put a +1/+1 counter on each other creature you control. Those creatures gain trample until end of turn.\n3/2\n"
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    miles = ResolvePermanent("Parsed Miles", owner: p1)

    expect(bears.power).to eq(3)
    expect(bears.keywords).to include(trample)
    expect(miles.keywords).not_to include(trample)
  end

  it "gives only that type the keyword (Ranger's Merit)" do
    text = "Parsed Rangers Merit {G}\nSorcery\nPut a +1/+1 counter on each Bear you control. They gain trample until end of turn.\n"
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    lions = ResolvePermanent("Savannah Lions", owner: p1)

    cast_and_resolve(card: Card("Parsed Rangers Merit", owner: p1), player: p1)

    expect(bears.power).to eq(3)
    expect(bears.keywords).to include(trample)
    expect(lions.keywords).not_to include(trample)
  end
end
