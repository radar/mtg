# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Coverage do
  let(:text) do
    "Test Beast {2}{G}\nCreature — Beast\nFlying\nTotally Made Up Mechanic\nTrample\n2/2\n"
  end

  it "reports every line instead of stopping at the first unsupported one" do
    report = described_class.check("Test Beast {2}{G}\nCreature — Beast\nBogus One\nFlying\nBogus Two\n2/2\n")
    expect(report.understood).to eq(["Flying"])
    expect(report.unsupported.map(&:text)).to eq(["Bogus One", "Bogus Two"])
    expect(report).not_to be_supported
  end

  it "is supported when every line is understood" do
    report = described_class.check("Test Beast {2}{G}\nCreature — Beast\nFlying\n2/2\n")
    expect(report).to be_supported
    expect(report.to_s).to include("1 understood, 0 unsupported")
  end

  it "lists unsupported lines in the printed report" do
    expect(described_class.check(text).to_s).to include("FAIL Totally Made Up Mechanic")
  end
end
